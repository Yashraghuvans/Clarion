@IsTest
public class PicInvestigationTestData {
    @TestVisible
    private static Id runnerUserId;

    public class DemoBundle {
        public Account plant;
        public Product2 pump;
        public Asset primaryAsset;
        public Asset siblingAsset;
        public List<WorkOrder> workOrders;
        public Id runnerUserId;
    }

    public static Id getRunnerUserId() {
        return getRunnerUser().Id;
    }

    /**
     * Returns the demo user created in createDemoBundle. Queries by name because
     * static state from @TestSetup is not visible to test methods in managed packages.
     */
    public static User getRunnerUser() {
        List<User> users = queryPicRunnerUsers();
        System.assert(!users.isEmpty(), 'PIC test runner missing — ensure createDemoBundle ran in @TestSetup.');
        return users[0];
    }

    private static List<User> queryPicRunnerUsers() {
        if (Test.isRunningTest()) {
            return [
                SELECT Id
                FROM User
                WHERE LastName = 'PIC Test runner'
                LIMIT 1
            ];
        }
        return [
            SELECT Id
            FROM User
            WHERE LastName = 'PIC Test runner'
            WITH USER_MODE
            LIMIT 1
        ];
    }

    public static DemoBundle createDemoBundle() {
        User runner = createStandardUser('runner');
        assignCopilotPermset(runner);
        runnerUserId = runner.Id;

        DemoBundle bundle = new DemoBundle();
        bundle.runnerUserId = runner.Id;

        System.runAs(runner) {
            Account plant = new Account(Name = 'Test Plant');
            insert plant;

            Product2 pump = new Product2(
                Name = 'Test Pump',
                IsActive = true,
                Family = 'Centrifugal Pump'
            );
            insert pump;

            Asset primaryAsset = new Asset(
                Name = 'Test Pump A',
                AccountId = plant.Id,
                Product2Id = pump.Id,
                Status = 'Installed'
            );
            Asset siblingAsset = new Asset(
                Name = 'Test Pump B',
                AccountId = plant.Id,
                Product2Id = pump.Id,
                Status = 'Installed'
            );
            insert new List<Asset>{ primaryAsset, siblingAsset };

            Id territoryId = ensureServiceTerritoryId();
            List<WorkOrder> workOrders = new List<WorkOrder>{
                buildCompletedWorkOrder(
                    plant.Id,
                    primaryAsset.Id,
                    runner.Id,
                    territoryId,
                    'Bearing repeat 1',
                    -8,
                    -7,
                    'BEARING-021',
                    'Vibration high',
                    'Regreased bearing'
                ),
                buildCompletedWorkOrder(
                    plant.Id,
                    primaryAsset.Id,
                    runner.Id,
                    territoryId,
                    'Bearing repeat 2',
                    -31,
                    -30,
                    'BEARING-021',
                    'Heat at housing',
                    'Replaced bearing'
                ),
                buildCompletedWorkOrder(
                    plant.Id,
                    siblingAsset.Id,
                    runner.Id,
                    territoryId,
                    'Sibling bearing',
                    -16,
                    -15,
                    'BEARING-021',
                    'Same code on sibling asset',
                    'Aligned coupling'
                )
            };
            insert workOrders;

            bundle.plant = plant;
            bundle.pump = pump;
            bundle.primaryAsset = primaryAsset;
            bundle.siblingAsset = siblingAsset;
            bundle.workOrders = workOrders;
        }

        assignCopilotPermset(new User(Id = UserInfo.getUserId()));
        return bundle;
    }

    private static WorkOrder buildCompletedWorkOrder(
        Id accountId,
        Id assetId,
        Id ownerId,
        Id serviceTerritoryId,
        String subject,
        Integer startOffsetDays,
        Integer endOffsetDays,
        String failureCode,
        String notes,
        String resolution
    ) {
        WorkOrder wo = new WorkOrder(
            AccountId = accountId,
            AssetId = assetId,
            OwnerId = ownerId,
            Subject = subject,
            Status = 'Completed',
            StartDate = Date.today().addDays(startOffsetDays),
            EndDate = Date.today().addDays(endOffsetDays),
            PIC_Failure_Code__c = failureCode,
            PIC_Technician_Notes__c = notes,
            PIC_Resolution_Summary__c = resolution
        );
        if (serviceTerritoryId != null) {
            wo.ServiceTerritoryId = serviceTerritoryId;
        }
        return wo;
    }

    private static Id ensureServiceTerritoryId() {
        if (!Schema.sObjectType.ServiceTerritory.isCreateable()) {
            return null;
        }
        List<ServiceTerritory> existing = [SELECT Id FROM ServiceTerritory WITH USER_MODE LIMIT 1];
        if (!existing.isEmpty()) {
            return existing[0].Id;
        }
        if (!Schema.sObjectType.OperatingHours.isCreateable()) {
            return null;
        }
        OperatingHours hours = new OperatingHours(
            Name = 'PIC Test Hours',
            TimeZone = 'America/Los_Angeles'
        );
        insert hours;
        ServiceTerritory territory = new ServiceTerritory(
            Name = 'PIC Test Territory',
            OperatingHoursId = hours.Id,
            IsActive = true
        );
        insert territory;
        return territory.Id;
    }

    public static User createStandardUser(String aliasSuffix) {
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' WITH USER_MODE LIMIT 1];
        User u = new User(
            Alias = ('u' + aliasSuffix).left(8),
            Email = 'pic.test.' + aliasSuffix + '@example.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'PIC Test ' + aliasSuffix,
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = p.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            Username = 'pic.test.' + aliasSuffix + '.' + System.currentTimeMillis() + '@example.com'
        );
        insert u;
        return u;
    }

    public static void assignCopilotPermset(User u) {
        if (u == null || u.Id == null) {
            return;
        }
        List<PermissionSet> permSets = queryCopilotPermissionSet();
        if (permSets.isEmpty()) {
            return;
        }
        PermissionSet ps = permSets[0];
        if (!existingAssignment(u.Id, ps.Id).isEmpty()) {
            return;
        }
        try {
            insert new PermissionSetAssignment(AssigneeId = u.Id, PermissionSetId = ps.Id);
        } catch (DmlException e) {
            if (!e.getMessage().contains('DUPLICATE_VALUE')) {
                throw e;
            }
        }
    }

    private static List<PermissionSet> queryCopilotPermissionSet() {
        if (Test.isRunningTest()) {
            return [
                SELECT Id
                FROM PermissionSet
                WHERE
                    Name IN (
                        'Plant_Intelligence_Copilot_User',
                        'clarion__Plant_Intelligence_Copilot_User'
                    )
                    OR Label = 'Plant Intelligence Copilot User'
                LIMIT 1
            ];
        }
        return [
            SELECT Id
            FROM PermissionSet
            WHERE Name = 'Plant_Intelligence_Copilot_User'
            WITH USER_MODE
            LIMIT 1
        ];
    }

    private static List<PermissionSetAssignment> existingAssignment(Id userId, Id permsetId) {
        if (Test.isRunningTest()) {
            return [
                SELECT Id
                FROM PermissionSetAssignment
                WHERE AssigneeId = :userId AND PermissionSetId = :permsetId
                LIMIT 1
            ];
        }
        return [
            SELECT Id
            FROM PermissionSetAssignment
            WHERE AssigneeId = :userId AND PermissionSetId = :permsetId
            WITH USER_MODE
            LIMIT 1
        ];
    }
}
