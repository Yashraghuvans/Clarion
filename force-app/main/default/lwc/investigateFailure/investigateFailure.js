import { LightningElement, api, wire } from 'lwc';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import { refreshApex } from '@salesforce/apex';
import ASSET_FIELD from '@salesforce/schema/WorkOrder.AssetId';
import investigate from '@salesforce/apex/AssetInvestigationService.investigate';
import getLastInvestigation from '@salesforce/apex/AssetInvestigationService.getLastInvestigation';
import saveLastInvestigation from '@salesforce/apex/AssetInvestigationService.saveLastInvestigation';

const HISTORY_COLUMNS = [
    {
        label: 'Work order',
        fieldName: 'workOrderUrl',
        type: 'url',
        typeAttributes: { label: { fieldName: 'workOrderLinkLabel' }, target: '_blank' }
    },
    { label: 'Closed', fieldName: 'closedDate', type: 'text' },
    { label: 'Failure code', fieldName: 'failureCode', type: 'text' },
    { label: 'Resolution', fieldName: 'resolutionSummary', type: 'text', wrapText: true },
    { label: 'Technician notes', fieldName: 'technicianNotes', type: 'text', wrapText: true }
];

const SIMILAR_COLUMNS = [
    {
        label: 'Work order',
        fieldName: 'workOrderUrl',
        type: 'url',
        typeAttributes: { label: { fieldName: 'workOrderLinkLabel' }, target: '_blank' }
    },
    { label: 'Closed', fieldName: 'closedDate', type: 'text' },
    { label: 'Code', fieldName: 'failureCode', type: 'text' },
    { label: 'Same asset', fieldName: 'sameAssetLabel', type: 'text' },
    { label: 'Resolution', fieldName: 'resolutionSummary', type: 'text', wrapText: true }
];

const CAUSE_COLUMNS = [
    { label: 'Status', fieldName: 'verificationStatus', type: 'text' },
    { label: 'Confidence', fieldName: 'confidence', type: 'text' },
    { label: 'Suggested cause', fieldName: 'causeLabel', type: 'text', wrapText: true },
    { label: 'Evidence', fieldName: 'evidenceSummary', type: 'text', wrapText: true }
];

function workOrderLinkFields(workOrderId) {
    if (!workOrderId) {
        return { workOrderUrl: null, workOrderLinkLabel: '—' };
    }
    return {
        workOrderUrl: `/lightning/r/WorkOrder/${workOrderId}/view`,
        workOrderLinkLabel: 'Open record'
    };
}

export default class InvestigateFailure extends LightningElement {
    @api recordId;
    @api objectApiName;

    isLoading = false;
    showModal = false;
    errorMessage;
    saveWarning;
    result;
    savedSnapshot;

    historyColumns = HISTORY_COLUMNS;
    similarColumns = SIMILAR_COLUMNS;
    causeColumns = CAUSE_COLUMNS;

    wiredSavedResult;

    @wire(getRecord, { recordId: '$recordId', fields: [ASSET_FIELD] })
    workOrderRecord;

    @wire(getLastInvestigation, { assetId: '$assetId' })
    wiredSaved(value) {
        this.wiredSavedResult = value;
        if (value.data) {
            this.savedSnapshot = value.data;
        } else if (value.error) {
            this.savedSnapshot = { hasSnapshot: false };
        }
    }

    get assetId() {
        if (this.objectApiName === 'Asset') {
            return this.recordId;
        }
        if (this.objectApiName === 'WorkOrder' && this.workOrderRecord.data) {
            return getFieldValue(this.workOrderRecord.data, ASSET_FIELD);
        }
        return null;
    }

    get hasSavedInvestigation() {
        return this.savedSnapshot?.hasSnapshot === true;
    }

    get lastInvestigationLabel() {
        if (!this.hasSavedInvestigation) {
            return '';
        }
        const when = this.savedSnapshot.savedAt
            ? new Date(this.savedSnapshot.savedAt).toLocaleString()
            : 'recently';
        const who = this.savedSnapshot.savedByName || 'a teammate';
        return `Last investigation saved ${when} by ${who}. Visible to everyone with access to this asset.`;
    }

    get hasResult() {
        return this.result != null;
    }

    get modalTitle() {
        const name = this.result?.assetName || 'Asset';
        return `CLARION — ${name}`;
    }

    get modeLabel() {
        if (!this.result) {
            return '';
        }
        if (this.result.mode === 'AI_ASSISTED') {
            return 'AI-assisted brief (suggested causes — not confirmed)';
        }
        if (this.result.mode === 'RAW_HISTORY_AI_UNAVAILABLE') {
            return 'Evidence only — AI analysis unavailable';
        }
        if (this.result.mode === 'RAW_HISTORY') {
            return this.result.aiEnabled === false
                ? 'Raw history (AI disabled)'
                : 'Raw history (insufficient data for AI)';
        }
        return this.result.mode;
    }

    get modeBadgeClass() {
        if (!this.result) {
            return 'slds-badge';
        }
        if (this.result.mode === 'AI_ASSISTED') {
            return 'slds-badge slds-theme_success';
        }
        if (this.result.mode === 'RAW_HISTORY_AI_UNAVAILABLE') {
            return 'slds-badge slds-theme_warning';
        }
        return 'slds-badge slds-theme_info';
    }

    get aiStatusMessage() {
        return this.result?.aiStatusMessage;
    }

    get showAiStatusBanner() {
        return this.result?.mode === 'RAW_HISTORY_AI_UNAVAILABLE' && this.result?.aiStatusMessage;
    }

    get hasAiBrief() {
        return this.result?.aiBrief != null;
    }

    get aiSummary() {
        return this.result?.aiBrief?.summary;
    }

    get hasMissingInfo() {
        return (this.result?.aiBrief?.missingInformation?.length ?? 0) > 0;
    }

    get hasRecommendedChecks() {
        return (this.result?.aiBrief?.recommendedChecks?.length ?? 0) > 0;
    }

    get missingInfoRows() {
        const items = this.result?.aiBrief?.missingInformation ?? [];
        return items.map((item, index) => ({ key: `missing-${index}`, label: item }));
    }

    get recommendedCheckRows() {
        const items = this.result?.aiBrief?.recommendedChecks ?? [];
        return items.map((item, index) => ({ key: `check-${index}`, label: item }));
    }

    get primaryFailureCode() {
        return this.result?.primaryFailureCode || '—';
    }

    get assetFamily() {
        return this.result?.assetFamily || '—';
    }

    get dataQuality() {
        return this.result?.failureHistory?.dataQuality || '—';
    }

    get dataQualityBadgeClass() {
        const q = this.result?.failureHistory?.dataQuality;
        if (q === 'SUFFICIENT') {
            return 'slds-badge slds-theme_success';
        }
        if (q === 'SPARSE') {
            return 'slds-badge slds-theme_warning';
        }
        if (q === 'INSUFFICIENT') {
            return 'slds-badge slds-theme_error';
        }
        return 'slds-badge';
    }

    get historyCount() {
        return this.result?.failureHistory?.recordCount ?? 0;
    }

    get similarCount() {
        return this.result?.similarFailures?.matchCount ?? 0;
    }

    get repeatOnAssetCount() {
        const code = this.result?.primaryFailureCode;
        const records = this.result?.failureHistory?.records ?? [];
        if (!code) {
            return 0;
        }
        return records.filter((r) => r.failureCode === code).length;
    }

    get repeatSignalPercent() {
        const max = Math.max(this.historyCount, 1);
        return Math.min(100, Math.round((this.repeatOnAssetCount / max) * 100));
    }

    get hasFailureCodeChart() {
        return this.failureCodeChartRows.length > 0;
    }

    get failureCodeChartRows() {
        const records = this.result?.failureHistory?.records ?? [];
        const counts = new Map();
        records.forEach((rec) => {
            const code = rec.failureCode || 'Unknown';
            counts.set(code, (counts.get(code) || 0) + 1);
        });
        const entries = [...counts.entries()].sort((a, b) => b[1] - a[1]);
        const maxCount = Math.max(...entries.map((e) => e[1]), 1);
        const primary = this.result?.primaryFailureCode;
        return entries.map(([code, count]) => {
            const width = Math.round((count / maxCount) * 100);
            return {
                key: code,
                code,
                count,
                barClass: code === primary ? 'chart-bar chart-bar_primary' : 'chart-bar',
                barStyle: `width: ${width}%`
            };
        });
    }

    get hasSimilarSplitChart() {
        return (this.result?.similarFailures?.matchCount ?? 0) > 0;
    }

    get similarOnThisAssetCount() {
        const matches = this.result?.similarFailures?.matches ?? [];
        return matches.filter((m) => m.sameAssetAsOriginal).length;
    }

    get similarOnFleetCount() {
        const matches = this.result?.similarFailures?.matches ?? [];
        return matches.filter((m) => !m.sameAssetAsOriginal).length;
    }

    get similarOnAssetBarWidth() {
        const total = this.similarOnThisAssetCount + this.similarOnFleetCount;
        if (total === 0) {
            return 0;
        }
        return Math.round((this.similarOnThisAssetCount / total) * 100);
    }

    get similarOnFleetBarWidth() {
        const total = this.similarOnThisAssetCount + this.similarOnFleetCount;
        if (total === 0) {
            return 0;
        }
        return Math.round((this.similarOnFleetCount / total) * 100);
    }

    get similarAssetSegmentStyle() {
        return `width: ${this.similarOnAssetBarWidth}%`;
    }

    get similarFleetSegmentStyle() {
        return `width: ${this.similarOnFleetBarWidth}%`;
    }

    get procedureFound() {
        return this.result?.approvedProcedure?.procedureFound === true;
    }

    get procedureReference() {
        return this.result?.approvedProcedure?.procedureReference;
    }

    get procedureSummary() {
        return this.result?.approvedProcedure?.procedureSummary;
    }

    get procedureVersion() {
        return this.result?.approvedProcedure?.procedureVersion;
    }

    get hasHistoryTable() {
        return this.historyTableData.length > 0;
    }

    get hasSimilarTable() {
        return this.similarTableData.length > 0;
    }

    get hasCauseTable() {
        return this.causeTableData.length > 0;
    }

    get historyTableData() {
        const records = this.result?.failureHistory?.records ?? [];
        return records.map((rec, index) => ({
            id: rec.workOrderId || `history-${index}`,
            closedDate: rec.closedDate || '—',
            failureCode: rec.failureCode || '—',
            resolutionSummary: rec.resolutionSummary || '—',
            technicianNotes: rec.technicianNotes || '—',
            ...workOrderLinkFields(rec.workOrderId)
        }));
    }

    get similarTableData() {
        const matches = this.result?.similarFailures?.matches ?? [];
        return matches.map((rec, index) => ({
            id: rec.workOrderId || `similar-${index}`,
            closedDate: rec.closedDate || '—',
            failureCode: rec.failureCode || '—',
            sameAssetLabel: rec.sameAssetAsOriginal ? 'Yes' : 'No',
            resolutionSummary: rec.resolutionSummary || '—',
            ...workOrderLinkFields(rec.workOrderId)
        }));
    }

    get causeTableData() {
        const causes = this.result?.aiBrief?.rankedCauses ?? [];
        return causes.map((cause, index) => ({
            id: `cause-${index}`,
            verificationStatus: cause.verificationStatus || 'Suggested',
            confidence: cause.confidence || '—',
            causeLabel: cause.causeLabel || '—',
            evidenceSummary: cause.evidenceSummary || '—'
        }));
    }

    handleViewSaved() {
        this.errorMessage = undefined;
        this.saveWarning = undefined;
        try {
            this.result = JSON.parse(this.savedSnapshot.investigationJson);
            this.showModal = true;
        } catch (e) {
            this.errorMessage = 'Saved investigation could not be loaded. Run Re-investigate.';
        }
    }

    async handleInvestigate() {
        this.errorMessage = undefined;
        this.saveWarning = undefined;
        this.showModal = false;

        const targetAssetId = this.assetId;
        if (!targetAssetId) {
            this.errorMessage =
                this.objectApiName === 'WorkOrder'
                    ? 'This Work Order has no linked Asset, or asset data is still loading.'
                    : 'Asset Id is not available on this page.';
            return;
        }

        this.isLoading = true;
        try {
            this.result = await investigate({ assetId: targetAssetId });
            this.showModal = true;
            await this.saveSnapshot(targetAssetId);
        } catch (error) {
            this.errorMessage = this.reduceError(error);
        } finally {
            this.isLoading = false;
        }
    }

    // A failed save (e.g. read-only access to the Asset) must not hide the result.
    async saveSnapshot(assetId) {
        try {
            await saveLastInvestigation({
                assetId,
                investigationJson: JSON.stringify(this.result)
            });
            if (this.wiredSavedResult) {
                await refreshApex(this.wiredSavedResult);
            }
        } catch (error) {
            this.saveWarning = `This investigation could not be saved to the Asset: ${this.reduceError(error)}`;
        }
    }

    handleCloseModal() {
        this.showModal = false;
    }

    handleBackdropClick() {
        this.showModal = false;
    }

    handleModalClick(event) {
        event.stopPropagation();
    }

    reduceError(error) {
        if (Array.isArray(error?.body)) {
            return error.body.map((e) => e.message).join(', ');
        }
        if (typeof error?.body?.message === 'string') {
            return error.body.message;
        }
        if (typeof error?.message === 'string') {
            return error.message;
        }
        return 'Investigation failed. Try again or contact your administrator.';
    }
}
