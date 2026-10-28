@IsTest
private class PicAssetDirectoryServiceTest {
    @IsTest
    static void listAssetsForDashboard_returnsRows() {
        PicInvestigationTestData.createDemoBundle();

        System.runAs(PicInvestigationTestData.getRunnerUser()) {
            Test.startTest();
            List<PicAssetDirectoryService.AssetRow> rows = PicAssetDirectoryService.listAssetsForDashboard();
            Test.stopTest();

            System.assert(!rows.isEmpty());
        }
    }
}
