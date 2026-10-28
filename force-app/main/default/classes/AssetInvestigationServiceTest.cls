@IsTest
private class AssetInvestigationServiceTest {
    @TestSetup
    static void setup() {
        PicInvestigationTestData.createDemoBundle();
    }

    @IsTest
    static void investigate_returnsRawHistoryWithPatterns() {
        System.runAs(PicInvestigationTestData.getRunnerUser()) {
            Asset asset = [SELECT Id FROM Asset WHERE Name = 'Test Pump A' WITH USER_MODE LIMIT 1];

            Test.startTest();
            AssetInvestigationService.InvestigationResponse response = AssetInvestigationService.investigate(
                asset.Id
            );
            Test.stopTest();

            System.assertEquals(AssetInvestigationService.MODE_AI_ASSISTED, response.mode);
            System.assertNotEquals(null, response.aiBrief);
            System.assertEquals('BEARING-021', response.primaryFailureCode);
            System.assertEquals('Centrifugal Pump', response.assetFamily);
            System.assertEquals(2, response.failureHistory.recordCount);
            System.assertEquals(
                AssetInvestigationService.DATA_QUALITY_SUFFICIENT,
                response.failureHistory.dataQuality
            );
            System.assert(response.similarFailures.matchCount >= 2);
            System.assertEquals(true, response.approvedProcedure.procedureFound);
        }
    }

    @IsTest
    static void investigate_sparseDataWhenSingleWorkOrder() {
        System.runAs(PicInvestigationTestData.getRunnerUser()) {
            Asset asset = [SELECT Id FROM Asset WHERE Name = 'Test Pump B' WITH USER_MODE LIMIT 1];
            delete [SELECT Id FROM WorkOrder WHERE AssetId = :asset.Id WITH USER_MODE];

            WorkOrder onlyOne = new WorkOrder(
                AccountId = [SELECT AccountId FROM Asset WHERE Id = :asset.Id WITH USER_MODE].AccountId,
                AssetId = asset.Id,
                OwnerId = UserInfo.getUserId(),
                Subject = 'Single event',
                Status = 'Completed',
                StartDate = Date.today().addDays(-1),
                EndDate = Date.today(),
                PIC_Failure_Code__c = 'SEAL-008'
            );
            List<ServiceTerritory> territories = [
                SELECT Id
                FROM ServiceTerritory
                WITH USER_MODE
                LIMIT 1
            ];
            if (!territories.isEmpty()) {
                onlyOne.ServiceTerritoryId = territories[0].Id;
            }
            insert onlyOne;

            Test.startTest();
            AssetInvestigationService.InvestigationResponse response = AssetInvestigationService.investigate(
                asset.Id
            );
            Test.stopTest();

            System.assertEquals(
                AssetInvestigationService.DATA_QUALITY_SPARSE,
                response.failureHistory.dataQuality
            );
            System.assertEquals(1, response.failureHistory.recordCount);
            System.assertEquals(AssetInvestigationService.MODE_AI_ASSISTED, response.mode);
        }
    }

    @IsTest
    static void investigate_aiFailureReturnsEvidenceOnlyMessage() {
        System.runAs(PicInvestigationTestData.getRunnerUser()) {
            Asset asset = [SELECT Id FROM Asset WHERE Name = 'Test Pump A' WITH USER_MODE LIMIT 1];
            AICalloutService.forceFailureForTest = true;

            Test.startTest();
            AssetInvestigationService.InvestigationResponse response = AssetInvestigationService.investigate(
                asset.Id
            );
            Test.stopTest();

            AICalloutService.forceFailureForTest = false;

            System.assertEquals(
                AssetInvestigationService.MODE_RAW_HISTORY_AI_UNAVAILABLE,
                response.mode
            );
            System.assertEquals(true, response.aiAttempted);
            System.assertNotEquals(null, response.aiStatusMessage);
            System.assertEquals(null, response.aiBrief);
            System.assert(response.failureHistory.recordCount > 0);
        }
    }

    @IsTest
    static void investigate_aiDisabledReturnsRawHistory() {
        PIC_Copilot_Settings__c settings = PIC_Copilot_Settings__c.getOrgDefaults();
        if (settings == null) {
            settings = new PIC_Copilot_Settings__c();
        }
        settings.AI_Enabled__c = false;
        upsert settings;

        System.runAs(PicInvestigationTestData.getRunnerUser()) {
            Asset asset = [SELECT Id FROM Asset WHERE Name = 'Test Pump A' WITH USER_MODE LIMIT 1];

            Test.startTest();
            AssetInvestigationService.InvestigationResponse response = AssetInvestigationService.investigate(
                asset.Id
            );
            Test.stopTest();

            System.assertEquals(AssetInvestigationService.MODE_RAW_HISTORY, response.mode);
            System.assertEquals(null, response.aiBrief);
        }
    }

    @IsTest
    static void investigate_accessDeniedReturnsEmptyHistory() {
        Asset asset = [SELECT Id FROM Asset WHERE Name = 'Test Pump A' WITH USER_MODE LIMIT 1];
        User restricted = PicInvestigationTestData.createStandardUser('restricted');

        Test.startTest();
        AssetInvestigationService.InvestigationResponse response;
        System.runAs(restricted) {
            response = AssetInvestigationService.investigate(asset.Id);
        }
        Test.stopTest();

        System.assertEquals(0, response.failureHistory.recordCount);
        System.assertEquals(
            AssetInvestigationService.DATA_QUALITY_INSUFFICIENT,
            response.failureHistory.dataQuality
        );
    }

    @IsTest
    static void saveAndGetLastInvestigation_roundTrip() {
        System.runAs(PicInvestigationTestData.getRunnerUser()) {
            Asset asset = [SELECT Id FROM Asset WHERE Name = 'Test Pump A' WITH USER_MODE LIMIT 1];
            AssetInvestigationService.InvestigationResponse response = AssetInvestigationService.investigate(
                asset.Id
            );
            String payload = JSON.serialize(response);

            Test.startTest();
            AssetInvestigationService.saveLastInvestigation(asset.Id, payload);
            AssetInvestigationService.SavedInvestigationSnapshot snapshot = AssetInvestigationService.getLastInvestigation(
                asset.Id
            );
            Test.stopTest();

            System.assertEquals(true, snapshot.hasSnapshot);
            System.assertEquals(payload, snapshot.investigationJson);
            System.assertNotEquals(null, snapshot.savedAt);
            System.assertNotEquals(null, snapshot.savedByName);
        }
    }
}
