@IsTest
private class SimilarFailureToolTest {
    @TestSetup
    static void setup() {
        PicInvestigationTestData.createDemoBundle();
    }

    @IsTest
    static void happyPath_findsMatchesAcrossFamily() {
        System.runAs(PicInvestigationTestData.getRunnerUser()) {
            Asset asset = [SELECT Id FROM Asset WHERE Name = 'Test Pump A' WITH USER_MODE LIMIT 1];
            SimilarFailureTool.Input input = new SimilarFailureTool.Input();
            input.failureCode = 'BEARING-021';
            input.assetFamily = 'Centrifugal Pump';
            input.originalAssetId = asset.Id;

            Test.startTest();
            List<SimilarFailureTool.Output> results = SimilarFailureTool.findSimilarFailures(
                new List<SimilarFailureTool.Input>{ input }
            );
            Test.stopTest();

            System.assertEquals(1, results.size());
            System.assert(results[0].matchCount >= 2);
            System.assertEquals(true, results[0].matches[0].sameAssetAsOriginal != null);
        }
    }

    @IsTest
    static void invocable_nullRequestList_returnsEmpty() {
        Test.startTest();
        List<SimilarFailureTool.Output> results = SimilarFailureTool.findSimilarFailures(null);
        Test.stopTest();

        System.assertEquals(0, results.size());
    }

    @IsTest
    static void invocable_nullInputEntry_returnsEmptyMatch() {
        Test.startTest();
        List<SimilarFailureTool.Output> results = SimilarFailureTool.findSimilarFailures(
            new List<SimilarFailureTool.Input>{ null }
        );
        Test.stopTest();

        System.assertEquals(1, results.size());
        System.assertEquals(0, results[0].matchCount);
    }

    @IsTest
    static void sparse_blankFailureCode() {
        SimilarFailureTool.Input input = new SimilarFailureTool.Input();
        input.failureCode = '';
        input.assetFamily = 'Centrifugal Pump';

        Test.startTest();
        List<SimilarFailureTool.Output> results = SimilarFailureTool.findSimilarFailures(
            new List<SimilarFailureTool.Input>{ input }
        );
        Test.stopTest();

        System.assertEquals(0, results[0].matchCount);
    }

    @IsTest
    static void accessDenied_noMatches() {
        Asset asset = [SELECT Id FROM Asset WHERE Name = 'Test Pump A' WITH USER_MODE LIMIT 1];
        User restricted = PicInvestigationTestData.createStandardUser('sf');

        SimilarFailureTool.Input input = new SimilarFailureTool.Input();
        input.failureCode = 'BEARING-021';
        input.assetFamily = 'Centrifugal Pump';
        input.originalAssetId = asset.Id;

        Test.startTest();
        List<SimilarFailureTool.Output> results;
        System.runAs(restricted) {
            results = SimilarFailureTool.findSimilarFailures(
                new List<SimilarFailureTool.Input>{ input }
            );
        }
        Test.stopTest();

        System.assertEquals(0, results[0].matchCount);
    }
}
