@IsTest
private class PicCopilotSettingsTest {
    @IsTest
    static void isAiEnabled_respectsOrgDefault() {
        PIC_Copilot_Settings__c settings = PIC_Copilot_Settings__c.getOrgDefaults();
        if (settings == null) {
            settings = new PIC_Copilot_Settings__c();
        }
        settings.AI_Enabled__c = false;
        settings.Prompt_Template_Developer_Name__c = '  PIC_Investigation_Brief  ';
        upsert settings;

        System.assertEquals(false, PicCopilotSettings.isAiEnabled());
        System.assertEquals('PIC_Investigation_Brief', PicCopilotSettings.getPromptTemplateDeveloperName());

        settings.AI_Enabled__c = true;
        settings.Prompt_Template_Developer_Name__c = null;
        upsert settings;
    }
}
