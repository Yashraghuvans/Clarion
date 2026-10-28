// Demo data for Plant Intelligence Copilot — Phase 0
// Run: sf apex run -o <alias> -f scripts/apex/loadDemoData.apex
// Idempotent: creates missing accounts, products, assets, and work orders by name.

Account plant = findOrCreateAccount('Riverside Processing Plant');

Product2 pump = findOrCreateProduct(
    'CP-4500 Centrifugal Pump',
    'CP-4500',
    'Centrifugal Pump'
);
Product2 compressor = findOrCreateProduct(
    'AC-200 Air Compressor',
    'AC-200',
    'Air Compressor'
);
Product2 motor = findOrCreateProduct(
    'IM-75 Induction Motor',
    'IM-75',
    'Induction Motor'
);
Product2 exchanger = findOrCreateProduct(
    'HX-900 Plate Exchanger',
    'HX-900',
    'Heat Exchanger'
);

Asset demoPumpA = findOrCreateAsset('Demo Pump A-12', plant.Id, pump.Id);
Asset demoPumpB = findOrCreateAsset('Demo Pump B-07', plant.Id, pump.Id);
Asset demoCompressor = findOrCreateAsset('Demo Compressor C-03', plant.Id, compressor.Id);
Asset demoMotor = findOrCreateAsset('Demo Motor D-15', plant.Id, motor.Id);
Asset demoExchanger = findOrCreateAsset('Demo Exchanger E-02', plant.Id, exchanger.Id);

Integer workOrdersCreated = 0;
workOrdersCreated += seedWorkOrdersIfMissing(
    demoPumpA.Id,
    plant.Id,
    new List<WorkOrder>{
        buildWorkOrder(
            plant.Id,
            demoPumpA.Id,
            'Repeat bearing vibration',
            -15,
            -14,
            'BEARING-021',
            'Elevated vibration at inboard bearing; grease darkened.',
            'Regreased bearing and aligned coupling; vibration within spec.'
        ),
        buildWorkOrder(
            plant.Id,
            demoPumpA.Id,
            'Bearing heat spike (repeat)',
            -46,
            -45,
            'BEARING-021',
            'Same bearing housing hot to touch after 2h run.',
            'Replaced inboard bearing; temporary fix until alignment check.'
        ),
        buildWorkOrder(
            plant.Id,
            demoPumpA.Id,
            'Mechanical seal weep',
            -91,
            -90,
            'SEAL-008',
            'Minor seal drip at gland; no spray.',
            'Adjusted gland and monitored; scheduled seal kit replacement.'
        )
    }
);
workOrdersCreated += seedWorkOrdersIfMissing(
    demoPumpB.Id,
    plant.Id,
    new List<WorkOrder>{
        buildWorkOrder(
            plant.Id,
            demoPumpB.Id,
            'Cavitation noise',
            -31,
            -30,
            'CAV-003',
            'Gravel-like noise at partial load; suction pressure low.',
            'Cleaned suction strainer; verified valve lineup.'
        ),
        buildWorkOrder(
            plant.Id,
            demoPumpB.Id,
            'Bearing trend on sibling unit',
            -20,
            -19,
            'BEARING-021',
            'Similar bearing code as Pump A-12; coupling misaligned.',
            'Aligned coupling; vibration reduced.'
        )
    }
);
workOrdersCreated += seedWorkOrdersIfMissing(
    demoCompressor.Id,
    plant.Id,
    new List<WorkOrder>{
        buildWorkOrder(
            plant.Id,
            demoCompressor.Id,
            'Discharge pressure low',
            -12,
            -11,
            'COMP-014',
            'Unload valve flutter at 90 PSI setpoint.',
            'Replaced unload valve kit.'
        )
    }
);
workOrdersCreated += seedWorkOrdersIfMissing(
    demoMotor.Id,
    plant.Id,
    new List<WorkOrder>{
        buildWorkOrder(
            plant.Id,
            demoMotor.Id,
            'Overcurrent trip',
            -8,
            -7,
            'MOTOR-005',
            'Starter tripped after 45 min; winding temp elevated.',
            'Verified load; cleaned starter contacts.'
        ),
        buildWorkOrder(
            plant.Id,
            demoMotor.Id,
            'Bearing noise',
            -60,
            -59,
            'BEARING-021',
            'Hum on DE bearing; grease hardened.',
            'Regreased and scheduled replacement.'
        )
    }
);
workOrdersCreated += seedWorkOrdersIfMissing(
    demoExchanger.Id,
    plant.Id,
    new List<WorkOrder>{
        buildWorkOrder(
            plant.Id,
            demoExchanger.Id,
            'Outlet temp drift',
            -25,
            -24,
            'HX-002',
            'Approach temperature 8F above design.',
            'Chemical clean; flow restored to design.'
        )
    }
);

System.debug(
    'CLARION seed complete. Primary demo Asset: ' +
        demoPumpA.Id +
        ' | Assets: 5 | New Work Orders: ' +
        workOrdersCreated
);

// --- helpers ---

Account findOrCreateAccount(String accountName) {
    List<Account> rows = [SELECT Id FROM Account WHERE Name = :accountName LIMIT 1];
    if (!rows.isEmpty()) {
        return rows[0];
    }
    Account a = new Account(Name = accountName);
    insert a;
    return a;
}

Product2 findOrCreateProduct(String productName, String productCode, String family) {
    List<Product2> rows = [
        SELECT Id
        FROM Product2
        WHERE Name = :productName OR ProductCode = :productCode
        LIMIT 1
    ];
    if (!rows.isEmpty()) {
        return rows[0];
    }
    Product2 p = new Product2(
        Name = productName,
        ProductCode = productCode,
        IsActive = true,
        Family = family
    );
    insert p;
    return p;
}

Asset findOrCreateAsset(String assetName, Id accountId, Id product2Id) {
    List<Asset> rows = [SELECT Id FROM Asset WHERE Name = :assetName LIMIT 1];
    if (!rows.isEmpty()) {
        return rows[0];
    }
    Asset a = new Asset(
        Name = assetName,
        AccountId = accountId,
        Product2Id = product2Id,
        Status = 'Installed'
    );
    insert a;
    return a;
}

WorkOrder buildWorkOrder(
    Id accountId,
    Id assetId,
    String subject,
    Integer startDaysOffset,
    Integer endDaysOffset,
    String failureCode,
    String techNotes,
    String resolution
) {
    return new WorkOrder(
        AccountId = accountId,
        AssetId = assetId,
        Subject = subject,
        Status = 'Completed',
        StartDate = Date.today().addDays(startDaysOffset),
        EndDate = Date.today().addDays(endDaysOffset),
        PIC_Failure_Code__c = failureCode,
        PIC_Technician_Notes__c = techNotes,
        PIC_Resolution_Summary__c = resolution
    );
}

Integer seedWorkOrdersIfMissing(Id assetId, Id accountId, List<WorkOrder> templates) {
    Integer existing = [
        SELECT COUNT()
        FROM WorkOrder
        WHERE AssetId = :assetId AND Status = 'Completed'
    ];
    if (existing > 0) {
        return 0;
    }
    insert templates;
    return templates.size();
}
