import { createElement } from 'lwc';
import InvestigateFailure from 'c/investigateFailure';
import investigate from '@salesforce/apex/AssetInvestigationService.investigate';
import getLastInvestigation from '@salesforce/apex/AssetInvestigationService.getLastInvestigation';
import saveLastInvestigation from '@salesforce/apex/AssetInvestigationService.saveLastInvestigation';

jest.mock(
    '@salesforce/apex/AssetInvestigationService.investigate',
    () => ({ default: jest.fn() }),
    { virtual: true }
);
jest.mock(
    '@salesforce/apex/AssetInvestigationService.getLastInvestigation',
    () => ({ default: jest.fn() }),
    { virtual: true }
);
jest.mock(
    '@salesforce/apex/AssetInvestigationService.saveLastInvestigation',
    () => ({ default: jest.fn() }),
    { virtual: true }
);

const MOCK_RESPONSE = {
    mode: 'AI_ASSISTED',
    aiEnabled: true,
    aiBrief: {
        summary: 'Investigation summary for demo asset.',
        rankedCauses: [
            {
                confidence: 'High',
                causeLabel: 'Repeat failure: BEARING-021',
                evidenceSummary: '2 matching work orders on asset.'
            }
        ],
        missingInformation: [],
        recommendedChecks: ['SOP-M-014']
    },
    assetId: '02i000000000001AAA',
    primaryFailureCode: 'BEARING-021',
    assetFamily: 'Centrifugal Pump',
    failureHistory: {
        recordCount: 2,
        dataQuality: 'SUFFICIENT',
        records: [
            {
                workOrderId: '0WO000000000001AAA',
                closedDate: '2026-10-01',
                failureCode: 'BEARING-021',
                resolutionSummary: 'Regreased bearing'
            }
        ]
    },
    similarFailures: {
        matchCount: 2,
        matches: [
            {
                workOrderId: '0WO000000000002AAA',
                failureCode: 'BEARING-021',
                sameAssetAsOriginal: true,
                closedDate: '2026-09-01',
                resolutionSummary: 'Replaced bearing'
            }
        ]
    },
    approvedProcedure: {
        procedureFound: true,
        procedureReference: 'SOP-M-014',
        procedureSummary: 'Inspect bearing housing'
    }
};

describe('c-investigate-failure', () => {
    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
        jest.clearAllMocks();
    });

    async function flushPromises() {
        return Promise.resolve();
    }

    it('renders button and calls investigate with asset record id', async () => {
        getLastInvestigation.mockResolvedValue({ hasSnapshot: false });
        saveLastInvestigation.mockResolvedValue();
        investigate.mockResolvedValue(MOCK_RESPONSE);

        const element = createElement('c-investigate-failure', {
            is: InvestigateFailure
        });
        element.recordId = '02i000000000001AAA';
        element.objectApiName = 'Asset';
        document.body.appendChild(element);

        const button = element.shadowRoot.querySelector('lightning-button');
        expect(button).not.toBeNull();
        button.click();

        await flushPromises();

        expect(investigate).toHaveBeenCalledWith({ assetId: '02i000000000001AAA' });
        expect(saveLastInvestigation).toHaveBeenCalled();

        const dialog = element.shadowRoot.querySelector('[role="dialog"]');
        expect(dialog).not.toBeNull();
        expect(element.shadowRoot.textContent).toContain('BEARING-021');
        expect(element.shadowRoot.textContent).toContain('AI-assisted brief');
        expect(element.shadowRoot.textContent).toContain('Failure code pattern');
    });

    it('renders visible error state on failed call', async () => {
        getLastInvestigation.mockResolvedValue({ hasSnapshot: false });
        investigate.mockRejectedValue({
            body: { message: 'Investigation failed' }
        });

        const element = createElement('c-investigate-failure', {
            is: InvestigateFailure
        });
        element.recordId = '02i000000000001AAA';
        element.objectApiName = 'Asset';
        document.body.appendChild(element);

        element.shadowRoot.querySelector('lightning-button').click();
        await flushPromises();

        const alert = element.shadowRoot.querySelector('[role="alert"]');
        expect(alert).not.toBeNull();
        expect(alert.textContent).toContain('Investigation failed');
    });

    it('shows the result and a warning when saving the snapshot fails', async () => {
        getLastInvestigation.mockResolvedValue({ hasSnapshot: false });
        investigate.mockResolvedValue(MOCK_RESPONSE);
        saveLastInvestigation.mockRejectedValue({ body: { message: 'No edit access' } });

        const element = createElement('c-investigate-failure', {
            is: InvestigateFailure
        });
        element.recordId = '02i000000000001AAA';
        element.objectApiName = 'Asset';
        document.body.appendChild(element);

        element.shadowRoot.querySelector('lightning-button').click();
        // eslint-disable-next-line @lwc/lwc/no-async-operation
        await new Promise((resolve) => setTimeout(resolve, 0));

        expect(element.shadowRoot.querySelector('[role="dialog"]')).not.toBeNull();
        expect(element.shadowRoot.textContent).toContain('could not be saved');
        expect(element.shadowRoot.textContent).toContain('No edit access');
    });
});
