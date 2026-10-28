@IsTest
private class ApprovedProcedureToolTest {
    @TestSetup
    static void setup() {
        PicInvestigationTestData.createDemoBundle();
    }

    @IsTest
    static void happyPath_findsProcedure() {
        ApprovedProcedureTool.Input input = new ApprovedProcedureTool.Input();
        input.failureCode = 'BEARING-021';
        input.assetFamily = 'Centrifugal Pump';

        Test.startTest();
        List<ApprovedProcedureTool.Output> results = ApprovedProcedureTool.getApprovedProcedure(
            new List<ApprovedProcedureTool.Input>{ input }
        );
        Test.stopTest();

        System.assertEquals(1, results.size());
        System.assertEquals(true, results[0].procedureFound);
        System.assertNotEquals(null, results[0].procedureReference);
    }

    @IsTest
    static void sparse_wrongAssetFamily() {
        ApprovedProcedureTool.Input input = new ApprovedProcedureTool.Input();
        input.failureCode = 'BEARING-021';
        input.assetFamily = 'Air Compressor';

        Test.startTest();
        List<ApprovedProcedureTool.Output> results = ApprovedProcedureTool.getApprovedProcedure(
            new List<ApprovedProcedureTool.Input>{ input }
        );
        Test.stopTest();

        System.assertEquals(false, results[0].procedureFound);
    }

    @IsTest
    static void sparse_unknownCode() {
        ApprovedProcedureTool.Input input = new ApprovedProcedureTool.Input();
        input.failureCode = 'UNKNOWN-999';

        Test.startTest();
        List<ApprovedProcedureTool.Output> results = ApprovedProcedureTool.getApprovedProcedure(
            new List<ApprovedProcedureTool.Input>{ input }
        );
        Test.stopTest();

        System.assertEquals(false, results[0].procedureFound);
        System.assertEquals(null, results[0].procedureReference);
    }

    @IsTest
    static void sparse_blankCode() {
        Test.startTest();
        List<ApprovedProcedureTool.Output> results = ApprovedProcedureTool.getApprovedProcedure(
            new List<ApprovedProcedureTool.Input>{ new ApprovedProcedureTool.Input() }
        );
        Test.stopTest();

        System.assertEquals(false, results[0].procedureFound);
    }
}
