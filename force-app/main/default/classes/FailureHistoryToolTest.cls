@IsTest
private class FailureHistoryToolTest {
    @TestSetup
    static void setup() {
        PicInvestigationTestData.createDemoBundle();
    }

    @IsTest
    static void happyPath_returnsHistory() {
        System.runAs(PicInvestigationTestData.getRunnerUser()) {
            Asset asset = [SELECT Id FROM Asset WHERE Name = 'Test Pump A' WITH USER_MODE LIMIT 1];
            FailureHistoryTool.Input input = new FailureHistoryTool.Input();
            input.assetId = asset.Id;

            Test.startTest();
            List<FailureHistoryTool.Output> results = FailureHistoryTool.getAssetFailureHistory(
                new List<FailureHistoryTool.Input>{ input }
            );
            Test.stopTest();

            System.assertEquals(1, results.size());
            System.assertEquals(2, results[0].recordCount);
        }
    }

    @IsTest
    static void sparse_missingAssetId() {
        Test.startTest();
        List<FailureHistoryTool.Output> results = FailureHistoryTool.getAssetFailureHistory(
            new List<FailureHistoryTool.Input>{ new FailureHistoryTool.Input() }
        );
        Test.stopTest();

        System.assertEquals(0, results[0].recordCount);
        System.assertEquals(
            AssetInvestigationService.DATA_QUALITY_INSUFFICIENT,
            results[0].dataQuality
        );
    }

    @IsTest
    static void accessDenied_emptyResult() {
        Asset asset = [SELECT Id FROM Asset WHERE Name = 'Test Pump A' WITH USER_MODE LIMIT 1];
        User restricted = PicInvestigationTestData.createStandardUser('fh');

        FailureHistoryTool.Input input = new FailureHistoryTool.Input();
        input.assetId = asset.Id;

        Test.startTest();
        List<FailureHistoryTool.Output> results;
        System.runAs(restricted) {
            results = FailureHistoryTool.getAssetFailureHistory(
                new List<FailureHistoryTool.Input>{ input }
            );
        }
        Test.stopTest();

        System.assertEquals(0, results[0].recordCount);
    }
}
