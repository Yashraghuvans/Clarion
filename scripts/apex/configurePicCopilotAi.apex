// Enable real Prompt Builder AI for CLARION (run after deploy + prompt template publish).
// sf apex run -o clarion-packaging -f scripts/apex/configurePicCopilotAi.apex

PIC_Copilot_Settings__c settings = PIC_Copilot_Settings__c.getOrgDefaults();
if (settings == null || settings.Id == null) {
    settings = new PIC_Copilot_Settings__c(SetupOwnerId = UserInfo.getOrganizationId());
}
settings.AI_Enabled__c = true;
settings.Prompt_Template_Developer_Name__c = 'PIC_Investigation_Brief';
upsert settings;

System.debug('CLARION AI configured. AI_Enabled=' + settings.AI_Enabled__c +
    ' | Prompt_Template=' + settings.Prompt_Template_Developer_Name__c);
