/**
 * Tool 3 — getApprovedProcedure
 * Contract: TOOLS.md
 */
public with sharing class ApprovedProcedureTool {
    public class Input {
        @InvocableVariable(label='Failure Code' required=true)
        public String failureCode;

        @InvocableVariable(label='Asset Family' required=false)
        public String assetFamily;
    }

    public class Output {
        @InvocableVariable
        @AuraEnabled
        public Boolean procedureFound;
        @InvocableVariable
        @AuraEnabled
        public String procedureReference;
        @InvocableVariable
        @AuraEnabled
        public String procedureSummary;
        @InvocableVariable
        @AuraEnabled
        public String procedureVersion;
    }

    @InvocableMethod(
        label='Get Approved Procedure'
        description='Returns an approved procedure reference for a failure code from bundled SOP data.'
    )
    public static List<Output> getApprovedProcedure(List<Input> requests) {
        List<Output> results = new List<Output>();
        if (requests == null) {
            return results;
        }
        for (Input req : requests) {
            String code = req == null ? null : req.failureCode;
            String family = req == null ? null : req.assetFamily;
            results.add(AssetInvestigationService.fetchApprovedProcedure(code, family));
        }
        return results;
    }
}
