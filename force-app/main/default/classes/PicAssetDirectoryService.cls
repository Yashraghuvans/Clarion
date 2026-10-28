public with sharing class PicAssetDirectoryService {
    public class AssetRow {
        @AuraEnabled
        public Id assetId;
        @AuraEnabled
        public String name;
        @AuraEnabled
        public String productName;
        @AuraEnabled
        public String status;
        @AuraEnabled
        public Integer completedWorkOrderCount;
    }

    @AuraEnabled(cacheable=true)
    public static List<AssetRow> listAssetsForDashboard() {
        List<AssetRow> rows = new List<AssetRow>();
        for (Asset a : [
            SELECT Id, Name, Status, Product2.Name, (SELECT Id FROM WorkOrders WHERE Status = 'Completed')
            FROM Asset
            WITH USER_MODE
            ORDER BY Name
            LIMIT 200
        ]) {
            AssetRow row = new AssetRow();
            row.assetId = a.Id;
            row.name = a.Name;
            row.productName = a.Product2 == null ? null : a.Product2.Name;
            row.status = a.Status;
            row.completedWorkOrderCount = a.WorkOrders.size();
            rows.add(row);
        }
        return rows;
    }
}
