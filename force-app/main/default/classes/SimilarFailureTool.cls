/**
 * Tool 2 — findSimilarFailures
 * Contract: TOOLS.md
 */
public with sharing class SimilarFailureTool {
    public class Input {
        @InvocableVariable(label='Failure Code' required=true)
        public String failureCode;

        @InvocableVariable(label='Asset Family' required=true)
        public String assetFamily;

        /** Optional: mark matches on the same asset */
        @InvocableVariable(label='Original Asset Id' required=false)
        public Id originalAssetId;
    }

    public class MatchRecord {
        @InvocableVariable
        @AuraEnabled
        public Id assetId;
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
        public String resolutionSummary;
        @InvocableVariable
        @AuraEnabled
        public Boolean sameAssetAsOriginal;
    }

    public class Output {
        @InvocableVariable
        @AuraEnabled
        public List<MatchRecord> matches;
        @InvocableVariable
        @AuraEnabled
        public Integer matchCount;
    }

    @InvocableMethod(
        label='Find Similar Failures'
        description='Finds completed Work Orders with the same failure code within an asset product family.'
    )
    public static List<Output> findSimilarFailures(List<Input> requests) {
        List<Output> results = new List<Output>();
        if (requests == null) {
            return results;
        }
        for (Input req : requests) {
            if (req == null) {
                Output empty = new Output();
                empty.matches = new List<MatchRecord>();
                empty.matchCount = 0;
                results.add(empty);
                continue;
            }
            Id originalAssetId = req.originalAssetId;
            results.add(
                AssetInvestigationService.fetchSimilarFailures(
                    req.failureCode,
                    req.assetFamily,
                    originalAssetId
                )
            );
        }
        return results;
    }
}
