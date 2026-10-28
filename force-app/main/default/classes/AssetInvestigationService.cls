/**
 * Orchestrates failure investigation: calls tool logic, assembles context.
 * Phase 2: optional AI-assisted brief when enabled and data is sufficient.
 */
public with sharing class AssetInvestigationService {
    public static final String MODE_RAW_HISTORY = 'RAW_HISTORY';
    public static final String MODE_AI_ASSISTED = 'AI_ASSISTED';
    public static final String MODE_RAW_HISTORY_AI_UNAVAILABLE = 'RAW_HISTORY_AI_UNAVAILABLE';
    public static final String DATA_QUALITY_SUFFICIENT = 'SUFFICIENT';
    public static final String DATA_QUALITY_SPARSE = 'SPARSE';
    public static final String DATA_QUALITY_INSUFFICIENT = 'INSUFFICIENT';

    @AuraEnabled
    public static InvestigationResponse investigate(Id assetId) {
        if (assetId == null) {
            throw new AuraHandledException('Asset Id is required.');
        }

        FailureHistoryTool.Output history = fetchFailureHistory(assetId);
        String failureCode = resolvePrimaryFailureCode(history);
        String assetFamily = resolveAssetFamily(assetId);

        SimilarFailureTool.Output similar = fetchSimilarFailures(failureCode, assetFamily, assetId);
        ApprovedProcedureTool.Output procedure = fetchApprovedProcedure(failureCode, assetFamily);
        String assetName = resolveAssetName(assetId);

        InvestigationResponse response = new InvestigationResponse();
        response.mode = MODE_RAW_HISTORY;
        response.assetId = assetId;
        response.assetName = assetName;
        response.primaryFailureCode = failureCode;
        response.assetFamily = assetFamily;
        response.failureHistory = history;
        response.similarFailures = similar;
        response.approvedProcedure = procedure;
        response.aiEnabled = PicCopilotSettings.isAiEnabled();

        if (shouldGenerateAiBrief(history, failureCode)) {
            response.aiAttempted = true;
            try {
                AICalloutService.BriefRequest briefRequest = new AICalloutService.BriefRequest();
                briefRequest.assetId = assetId;
                briefRequest.assetName = assetName;
                briefRequest.primaryFailureCode = failureCode;
                briefRequest.assetFamily = assetFamily;
                briefRequest.failureHistory = history;
                briefRequest.similarFailures = similar;
                briefRequest.approvedProcedure = procedure;
                AICalloutService.EvidenceBrief brief = AICalloutService.generateBrief(briefRequest);
                if (!AICalloutService.isBriefUsable(brief)) {
                    throw new AICalloutService.AICalloutException('AI returned unusable output.');
                }
                response.aiBrief = brief;
                response.mode = MODE_AI_ASSISTED;
            } catch (Exception e) {
                applyAiUnavailableFallback(response);
            }
        }

        return response;
    }

    @AuraEnabled(cacheable=true)
    public static SavedInvestigationSnapshot getLastInvestigation(Id assetId) {
        SavedInvestigationSnapshot snapshot = new SavedInvestigationSnapshot();
        if (assetId == null) {
            return snapshot;
        }
        List<Asset> assets = [
            SELECT
                PIC_Last_Investigation_JSON__c,
                PIC_Last_Investigation_At__c,
                PIC_Last_Investigation_By__c
            FROM Asset
            WHERE Id = :assetId
            WITH USER_MODE
            LIMIT 1
        ];
        if (assets.isEmpty()) {
            return snapshot;
        }
        Asset asset = assets[0];
        if (String.isBlank(asset.PIC_Last_Investigation_JSON__c)) {
            return snapshot;
        }
        snapshot.hasSnapshot = true;
        snapshot.investigationJson = asset.PIC_Last_Investigation_JSON__c;
        snapshot.savedAt = asset.PIC_Last_Investigation_At__c;
        snapshot.savedByName = asset.PIC_Last_Investigation_By__c;
        return snapshot;
    }

    @AuraEnabled
    public static void saveLastInvestigation(Id assetId, String investigationJson) {
        if (assetId == null) {
            throw new AuraHandledException('Asset Id is required.');
        }
        if (String.isBlank(investigationJson)) {
            throw new AuraHandledException('Investigation payload is required.');
        }
        if (investigationJson.length() > 120000) {
            throw new AuraHandledException('Investigation payload is too large to save.');
        }

        Asset updateRow = new Asset(
            Id = assetId,
            PIC_Last_Investigation_JSON__c = investigationJson,
            PIC_Last_Investigation_At__c = System.now(),
            PIC_Last_Investigation_By__c = UserInfo.getName()
        );
        SObjectAccessDecision decision = Security.stripInaccessible(
            AccessType.UPDATABLE,
            new List<Asset>{ updateRow }
        );
        update decision.getRecords();
    }

    private static Boolean shouldGenerateAiBrief(FailureHistoryTool.Output history, String failureCode) {
        if (!PicCopilotSettings.isAiEnabled()) {
            return false;
        }
        if (String.isBlank(failureCode)) {
            return false;
        }
        if (history == null || history.dataQuality == DATA_QUALITY_INSUFFICIENT) {
            return false;
        }
        return true;
    }

    private static void applyAiUnavailableFallback(InvestigationResponse response) {
        response.aiBrief = null;
        response.mode = MODE_RAW_HISTORY_AI_UNAVAILABLE;
        response.aiStatusMessage =
            'AI analysis could not be completed. Showing Work Order evidence only — not an AI diagnosis.';
    }

    private static String resolveAssetName(Id assetId) {
        if (assetId == null) {
            return null;
        }
        List<Asset> assets = [SELECT Name FROM Asset WHERE Id = :assetId WITH USER_MODE LIMIT 1];
        return assets.isEmpty() ? null : assets[0].Name;
    }

    public static FailureHistoryTool.Output fetchFailureHistory(Id assetId) {
        if (assetId == null) {
            return emptyFailureHistory();
        }
        FailureHistoryTool.Output output = new FailureHistoryTool.Output();
        List<WorkOrder> orders;
        try {
            orders = [
                SELECT Id, EndDate, PIC_Failure_Code__c, PIC_Technician_Notes__c, PIC_Resolution_Summary__c
                FROM WorkOrder
                WHERE AssetId = :assetId AND Status = 'Completed'
                WITH USER_MODE
                ORDER BY EndDate DESC NULLS LAST
                LIMIT 200
            ];
        } catch (System.QueryException e) {
            return emptyFailureHistory();
        }
        orders = stripReadableWorkOrders(orders);
        output.records = new List<FailureHistoryTool.HistoryRecord>();
        for (WorkOrder wo : orders) {
            FailureHistoryTool.HistoryRecord rec = new FailureHistoryTool.HistoryRecord();
            rec.workOrderId = wo.Id;
            rec.closedDate = wo.EndDate == null ? null : wo.EndDate.date();
            rec.failureCode = wo.PIC_Failure_Code__c;
            rec.technicianNotes = wo.PIC_Technician_Notes__c;
            rec.resolutionSummary = wo.PIC_Resolution_Summary__c;
            output.records.add(rec);
        }
        output.recordCount = output.records.size();
        output.dataQuality = classifyDataQuality(output.records);
        return output;
    }

    public static SimilarFailureTool.Output fetchSimilarFailures(
        String failureCode,
        String assetFamily,
        Id originalAssetId
    ) {
        SimilarFailureTool.Output output = new SimilarFailureTool.Output();
        output.matches = new List<SimilarFailureTool.MatchRecord>();
        output.matchCount = 0;

        if (String.isBlank(failureCode) || String.isBlank(assetFamily)) {
            return output;
        }

        List<WorkOrder> orders;
        try {
            orders = [
                SELECT Id, AssetId, EndDate, PIC_Failure_Code__c, PIC_Resolution_Summary__c
                FROM WorkOrder
                WHERE
                    Status = 'Completed'
                    AND PIC_Failure_Code__c = :failureCode
                    AND Asset.Product2.Family = :assetFamily
                WITH USER_MODE
                ORDER BY EndDate DESC NULLS LAST
                LIMIT 200
            ];
        } catch (System.QueryException e) {
            return output;
        }

        orders = stripReadableWorkOrders(orders);

        for (WorkOrder wo : orders) {
            SimilarFailureTool.MatchRecord match = new SimilarFailureTool.MatchRecord();
            match.assetId = wo.AssetId;
            match.workOrderId = wo.Id;
            match.closedDate = wo.EndDate == null ? null : wo.EndDate.date();
            match.failureCode = wo.PIC_Failure_Code__c;
            match.resolutionSummary = wo.PIC_Resolution_Summary__c;
            match.sameAssetAsOriginal = wo.AssetId == originalAssetId;
            output.matches.add(match);
        }
        output.matchCount = output.matches.size();
        return output;
    }

    public static ApprovedProcedureTool.Output fetchApprovedProcedure(String failureCode) {
        return fetchApprovedProcedure(failureCode, null);
    }

    public static ApprovedProcedureTool.Output fetchApprovedProcedure(
        String failureCode,
        String assetFamily
    ) {
        ApprovedProcedureTool.Output output = new ApprovedProcedureTool.Output();
        output.procedureFound = false;
        output.procedureReference = null;
        output.procedureSummary = null;

        if (String.isBlank(failureCode)) {
            return output;
        }

        StaticResource sr;
        try {
            sr = [
                SELECT Body
                FROM StaticResource
                WHERE Name = 'PIC_ApprovedProcedures'
                WITH USER_MODE
                LIMIT 1
            ];
        } catch (System.QueryException e) {
            return output;
        }

        Map<String, Object> root = (Map<String, Object>) JSON.deserializeUntyped(sr.Body.toString());
        if (!root.containsKey(failureCode)) {
            return output;
        }

        Map<String, Object> entry = (Map<String, Object>) root.get(failureCode);
        if (!isTrustedProcedure(entry, assetFamily)) {
            return output;
        }

        output.procedureFound = true;
        output.procedureReference = (String) entry.get('procedureReference');
        output.procedureSummary = (String) entry.get('procedureSummary');
        output.procedureVersion = (String) entry.get('version');
        return output;
    }

    private static Boolean isTrustedProcedure(Map<String, Object> entry, String assetFamily) {
        String status = entry.containsKey('approvalStatus')
            ? String.valueOf(entry.get('approvalStatus'))
            : null;
        if (String.isBlank(status) || status.toLowerCase() != 'approved') {
            return false;
        }

        Date today = Date.today();
        if (entry.containsKey('effectiveFrom') && entry.get('effectiveFrom') != null) {
            Date fromDate = parseProcedureDate(String.valueOf(entry.get('effectiveFrom')));
            if (fromDate != null && today < fromDate) {
                return false;
            }
        }
        if (entry.containsKey('effectiveTo') && entry.get('effectiveTo') != null) {
            Date toDate = parseProcedureDate(String.valueOf(entry.get('effectiveTo')));
            if (toDate != null && today > toDate) {
                return false;
            }
        }

        if (String.isNotBlank(assetFamily) && entry.containsKey('applicableFamilies')) {
            Object familiesRaw = entry.get('applicableFamilies');
            if (familiesRaw instanceof List<Object>) {
                List<Object> families = (List<Object>) familiesRaw;
                if (!families.isEmpty()) {
                    Boolean familyMatch = false;
                    for (Object fam : families) {
                        if (assetFamily == String.valueOf(fam)) {
                            familyMatch = true;
                            break;
                        }
                    }
                    if (!familyMatch) {
                        return false;
                    }
                }
            }
        }

        return true;
    }

    private static Date parseProcedureDate(String value) {
        if (String.isBlank(value) || value == 'null') {
            return null;
        }
        try {
            return Date.valueOf(value);
        } catch (Exception e) {
            return null;
        }
    }

    private static List<WorkOrder> stripReadableWorkOrders(List<WorkOrder> orders) {
        if (orders == null || orders.isEmpty()) {
            return orders;
        }
        SObjectAccessDecision decision = Security.stripInaccessible(AccessType.READABLE, orders);
        return (List<WorkOrder>) decision.getRecords();
    }

    private static String resolvePrimaryFailureCode(FailureHistoryTool.Output history) {
        if (history == null || history.records == null || history.records.isEmpty()) {
            return null;
        }
        for (FailureHistoryTool.HistoryRecord rec : history.records) {
            if (String.isNotBlank(rec.failureCode)) {
                return rec.failureCode;
            }
        }
        return null;
    }

    private static String resolveAssetFamily(Id assetId) {
        List<Asset> assets = [
            SELECT Product2.Family
            FROM Asset
            WHERE Id = :assetId
            WITH USER_MODE
            LIMIT 1
        ];
        if (assets.isEmpty() || assets[0].Product2 == null) {
            return null;
        }
        return assets[0].Product2.Family;
    }

    private static FailureHistoryTool.Output emptyFailureHistory() {
        FailureHistoryTool.Output output = new FailureHistoryTool.Output();
        output.records = new List<FailureHistoryTool.HistoryRecord>();
        output.recordCount = 0;
        output.dataQuality = DATA_QUALITY_INSUFFICIENT;
        return output;
    }

    private static String classifyDataQuality(List<FailureHistoryTool.HistoryRecord> records) {
        if (records == null || records.isEmpty()) {
            return DATA_QUALITY_INSUFFICIENT;
        }
        if (records.size() == 1) {
            return DATA_QUALITY_SPARSE;
        }
        return DATA_QUALITY_SUFFICIENT;
    }

    public class SavedInvestigationSnapshot {
        @AuraEnabled
        public Boolean hasSnapshot = false;
        @AuraEnabled
        public String investigationJson;
        @AuraEnabled
        public Datetime savedAt;
        @AuraEnabled
        public String savedByName;
    }

    public class InvestigationResponse {
        @AuraEnabled
        public String mode;
        @AuraEnabled
        public Id assetId;
        @AuraEnabled
        public String primaryFailureCode;
        @AuraEnabled
        public String assetFamily;
        @AuraEnabled
        public FailureHistoryTool.Output failureHistory;
        @AuraEnabled
        public SimilarFailureTool.Output similarFailures;
        @AuraEnabled
        public ApprovedProcedureTool.Output approvedProcedure;
        @AuraEnabled
        public AICalloutService.EvidenceBrief aiBrief;
        @AuraEnabled
        public Boolean aiEnabled;
        @AuraEnabled
        public String assetName;
        @AuraEnabled
        public Boolean aiAttempted;
        @AuraEnabled
        public String aiStatusMessage;
    }
}
