/**
 * AI narrative layer — evidence-linked brief from tool context only.
 *
 * Invocation paths (see ARCHITECTURE.md):
 * 1. Prompt Builder (native): when PIC_Copilot_Settings__c.Prompt_Template_Developer_Name__c is set,
 *    calls Prompt Builder via AICalloutPromptBridge (same-org REST generations API).
 * 2. Grounded composer (default): deterministic brief from tool payloads — no external HTTP.
 *
 * Causes are always labeled Suggested, never confirmed root cause.
 */
public with sharing class AICalloutService {
    @TestVisible
    private static Boolean forceFailureForTest = false;

    public class BriefRequest {
        public Id assetId;
        public String assetName;
        public String primaryFailureCode;
        public String assetFamily;
        public FailureHistoryTool.Output failureHistory;
        public SimilarFailureTool.Output similarFailures;
        public ApprovedProcedureTool.Output approvedProcedure;
    }

    public class RankedCause {
        /** Always "Suggested" — never Confirmed without engineer verification. */
        @AuraEnabled
        public String verificationStatus;
        @AuraEnabled
        public String causeLabel;
        @AuraEnabled
        public String confidence;
        @AuraEnabled
        public String evidenceSummary;
        @AuraEnabled
        public Id sourceWorkOrderId;
    }

    public class EvidenceBrief {
        @AuraEnabled
        public String summary;
        @AuraEnabled
        public List<RankedCause> rankedCauses;
        @AuraEnabled
        public List<String> missingInformation;
        @AuraEnabled
        public List<String> recommendedChecks;
        @AuraEnabled
        public String invocationPath;
    }

    public static EvidenceBrief generateBrief(BriefRequest request) {
        if (request == null) {
            throw new AICalloutException('Brief request is required.');
        }
        if (forceFailureForTest) {
            throw new AICalloutException('Simulated AI failure.');
        }

        String promptTemplate = PicCopilotSettings.getPromptTemplateDeveloperName();
        if (String.isNotBlank(promptTemplate)) {
            return AICalloutPromptBridge.invoke(promptTemplate, request);
        }
        return groundedCompose(request);
    }

    public static Boolean isBriefUsable(EvidenceBrief brief) {
        if (brief == null) {
            return false;
        }
        if (String.isBlank(brief.summary)) {
            return false;
        }
        return brief.rankedCauses != null && !brief.rankedCauses.isEmpty();
    }

    private static EvidenceBrief groundedCompose(BriefRequest request) {
        EvidenceBrief brief = new EvidenceBrief();
        brief.invocationPath = 'GroundedComposer';
        brief.rankedCauses = new List<RankedCause>();
        brief.missingInformation = new List<String>();
        brief.recommendedChecks = new List<String>();

        Integer repeatOnAsset = countSameCodeOnAsset(request);
        Integer similarCount = request.similarFailures == null ? 0 : request.similarFailures.matchCount;

        RankedCause primary = new RankedCause();
        applySuggestedCauseLabels(
            primary,
            'Repeat failure pattern for code ' + request.primaryFailureCode
        );
        primary.sourceWorkOrderId = firstWorkOrderId(request.failureHistory);
        if (repeatOnAsset >= 2) {
            primary.confidence = 'High';
            primary.evidenceSummary =
                repeatOnAsset +
                ' completed Work Order(s) on this asset share code ' +
                request.primaryFailureCode +
                ' (historical evidence — not a verified diagnosis).';
        } else if (similarCount >= 2) {
            primary.confidence = 'Medium';
            primary.evidenceSummary =
                similarCount +
                ' matching incidents in product family ' +
                request.assetFamily +
                ' (historical evidence — not a verified diagnosis).';
        } else {
            primary.confidence = 'Low';
            primary.evidenceSummary = 'Limited historical evidence for this code.';
        }
        brief.rankedCauses.add(primary);

        brief.missingInformation.add(
            'No cause in this brief is confirmed until reviewed by an authorized engineer.'
        );

        if (request.approvedProcedure != null && request.approvedProcedure.procedureFound) {
            brief.recommendedChecks.add(request.approvedProcedure.procedureReference);
            if (String.isNotBlank(request.approvedProcedure.procedureSummary)) {
                brief.recommendedChecks.add(request.approvedProcedure.procedureSummary);
            }
        } else if (String.isNotBlank(request.primaryFailureCode)) {
            brief.missingInformation.add(
                'No active approved procedure on file for failure code ' + request.primaryFailureCode + '.'
            );
        }

        if (request.failureHistory != null) {
            if (request.failureHistory.dataQuality == AssetInvestigationService.DATA_QUALITY_SPARSE) {
                brief.missingInformation.add(
                    'Only one completed Work Order on this asset — pattern confidence is limited.'
                );
            }
            if (request.failureHistory.dataQuality == AssetInvestigationService.DATA_QUALITY_INSUFFICIENT) {
                brief.missingInformation.add('No completed Work Order history available for this asset.');
            }
        }

        if (brief.recommendedChecks.isEmpty()) {
            brief.recommendedChecks.add(
                'Review recent technician notes and verify condition before restart.'
            );
        }

        String assetLabel = String.isNotBlank(request.assetName) ? request.assetName : 'this asset';
        brief.summary =
            'Suggested investigation for ' +
            assetLabel +
            ' (code ' +
            request.primaryFailureCode +
            '): ' +
            primary.evidenceSummary;

        return brief;
    }

    private static void applySuggestedCauseLabels(RankedCause cause, String label) {
        cause.verificationStatus = 'Suggested';
        cause.causeLabel = label;
    }

    private static Integer countSameCodeOnAsset(BriefRequest request) {
        if (request.failureHistory == null || request.failureHistory.records == null) {
            return 0;
        }
        Integer count = 0;
        for (FailureHistoryTool.HistoryRecord rec : request.failureHistory.records) {
            if (rec.failureCode == request.primaryFailureCode) {
                count++;
            }
        }
        return count;
    }

    private static Id firstWorkOrderId(FailureHistoryTool.Output history) {
        if (history == null || history.records == null || history.records.isEmpty()) {
            return null;
        }
        return history.records[0].workOrderId;
    }

    public class AICalloutException extends Exception {
    }
}
