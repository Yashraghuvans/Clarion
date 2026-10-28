/**
 * Tool 1 — getAssetFailureHistory
 * Contract: TOOLS.md
 */
public with sharing class FailureHistoryTool {
    public class Input {
        /** Salesforce Id of the Asset under investigation */
        @InvocableVariable(label='Asset Id' required=true)
        public Id assetId;
    }

    public class HistoryRecord {
        @InvocableVariable
        @AuraEnabled
        public Id workOrderId;
        @InvocableVariable
        @AuraEnabled
        public Date closedDate;
        @InvocableVariable
        @AuraEnabled
        public String failureCode;
        @InvocableVariable
        @AuraEnabled
        public String technicianNotes;
        @InvocableVariable
        @AuraEnabled
        public String resolutionSummary;
    }

    public class Output {
        @InvocableVariable
        @AuraEnabled
        public List<HistoryRecord> records;
        @InvocableVariable
        @AuraEnabled
        public Integer recordCount;
        /** SUFFICIENT | SPARSE | INSUFFICIENT */
        @InvocableVariable
        @AuraEnabled
        public String dataQuality;
    }

    @InvocableMethod(
        label='Get Asset Failure History'
        description='Returns completed Work Order history for an Asset with data quality classification.'
    )
    public static List<Output> getAssetFailureHistory(List<Input> requests) {
        List<Output> results = new List<Output>();
        if (requests == null) {
            return results;
        }
        for (Input req : requests) {
            if (req == null || req.assetId == null) {
                Output empty = new Output();
                empty.records = new List<HistoryRecord>();
                empty.recordCount = 0;
                empty.dataQuality = AssetInvestigationService.DATA_QUALITY_INSUFFICIENT;
                results.add(empty);
                continue;
            }
            results.add(AssetInvestigationService.fetchFailureHistory(req.assetId));
        }
        return results;
    }
}
