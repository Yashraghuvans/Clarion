public with sharing class PicCopilotSettings {
    public static Boolean isAiEnabled() {
        PIC_Copilot_Settings__c settings = PIC_Copilot_Settings__c.getOrgDefaults();
        if (settings == null || settings.Id == null) {
            return true;
        }
        return settings.AI_Enabled__c;
    }

    /**
     * When set, AICalloutService uses ConnectApi.EinsteinLLM.generateMessagesForPromptTemplate.
     * When blank, the portfolio grounded composer runs (deterministic, test-friendly).
     */
    public static String getPromptTemplateDeveloperName() {
        PIC_Copilot_Settings__c settings = PIC_Copilot_Settings__c.getOrgDefaults();
        if (settings == null || String.isBlank(settings.Prompt_Template_Developer_Name__c)) {
            return null;
        }
        return settings.Prompt_Template_Developer_Name__c.trim();
    }
}
