import { createElement, LightningElement } from 'lwc';
import AssetIntelligenceHub from 'c/assetIntelligenceHub';

jest.mock(
    'c/investigateFailure',
    () => {
        const { LightningElement: LE } = require('lwc');
        return {
            __esModule: true,
            default: class MockInvestigateFailure extends LE {}
        };
    },
    { virtual: true }
);

describe('c-asset-intelligence-hub', () => {
    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
    });

    it('mounts with a record id', () => {
        const element = createElement('c-asset-intelligence-hub', {
            is: AssetIntelligenceHub
        });
        element.recordId = '02i000000000001AAA';
        document.body.appendChild(element);

        expect(element.recordId).toBe('02i000000000001AAA');
        expect(element.shadowRoot.querySelector('lightning-card')).not.toBeNull();
    });
});
