import { LightningElement, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import listAssets from '@salesforce/apex/PicAssetDirectoryService.listAssetsForDashboard';

const COLUMNS = [
    { label: 'Asset', fieldName: 'name', type: 'text' },
    { label: 'Product', fieldName: 'productName', type: 'text' },
    { label: 'Status', fieldName: 'status', type: 'text' },
    { label: 'Completed WOs', fieldName: 'completedWorkOrderCount', type: 'number' },
    {
        type: 'action',
        typeAttributes: {
            rowActions: [{ label: 'Open hub', name: 'open' }]
        }
    }
];

export default class PicAssetDirectory extends NavigationMixin(LightningElement) {
    columns = COLUMNS;
    rows = [];
    errorMessage;

    @wire(listAssets)
    wiredAssets({ data, error }) {
        if (data) {
            this.rows = data;
            this.errorMessage = undefined;
        } else if (error) {
            this.rows = [];
            this.errorMessage = 'Could not load assets.';
        }
    }

    handleRowAction(event) {
        const actionName = event.detail.action.name;
        const row = event.detail.row;
        if (actionName === 'open' && row?.assetId) {
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: {
                    recordId: row.assetId,
                    objectApiName: 'Asset',
                    actionName: 'view'
                }
            });
        }
    }
}
