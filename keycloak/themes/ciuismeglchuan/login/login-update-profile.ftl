<!DOCTYPE html>
<html lang="${(locale.currentLanguageTag)!'it'}">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Completa il tuo profilo</title>
    <#if properties.styles?has_content>
        <#list properties.styles?split(' ') as style>
            <link href="${url.resourcesPath}/${style}" rel="stylesheet" />
        </#list>
    </#if>
</head>
<body>
<div class="top-bar">
    <div class="auth-buttons">
        <a href="<#if (client.baseUrl)?has_content>${client.baseUrl}<#else>/</#if>" class="btn btn-register">Home</a>
    </div>
</div>

<div class="container">
    <div class="homepage-logo">
        <img src="${url.resourcesPath}/img/logo.png" alt="Logo">
    </div>

    <div class="register-card">
        <h2 class="register-title" style="margin-bottom: 6px;">Ci siamo quasi!</h2>
        <p style="margin: 0 0 18px 0; font-size: 14px; color: #4b5563; text-align: center;">
            Completa i dati mancanti per accedere al tuo account.
        </p>

        <#assign emailVal = ''>
        <#assign firstNameVal = ''>
        <#assign lastNameVal = ''>

        <#if profile?? && profile.attributes??>
            <#list profile.attributes as attribute>
                <#if attribute.name == 'email'><#assign emailVal = (attribute.value!'')></#if>
                <#if attribute.name == 'firstName'><#assign firstNameVal = (attribute.value!'')></#if>
                <#if attribute.name == 'lastName'><#assign lastNameVal = (attribute.value!'')></#if>
            </#list>
        </#if>

        <#if !emailVal?has_content && user??><#assign emailVal = (user.email!'')></#if>
        <#if !firstNameVal?has_content && user??><#assign firstNameVal = (user.firstName!'')></#if>
        <#if !lastNameVal?has_content && user??><#assign lastNameVal = (user.lastName!'')></#if>

        <#if emailVal?has_content || firstNameVal?has_content || lastNameVal?has_content>
            <div style="background: #f8fafc; border: 1px solid #e2e8f0; border-radius: 10px; padding: 12px 14px; margin-bottom: 18px; display: flex; flex-direction: column; gap: 8px; text-align: left;">
                <#if emailVal?has_content>
                    <div style="display: flex; align-items: center; justify-content: space-between; font-size: 13.5px;">
                        <span style="color: #334155;">
                            <strong>Email:</strong> ${emailVal}
                        </span>
                        <span title="Email verificata" style="font-size: 12px; color: #64748b; background: #e2e8f0; padding: 2px 7px; border-radius: 6px;">🔒</span>
                    </div>
                </#if>

                <#if firstNameVal?has_content>
                    <div style="display: flex; align-items: center; justify-content: space-between; font-size: 13.5px;">
                        <span style="color: #334155;">
                            <strong>Nome:</strong> ${firstNameVal}
                        </span>
                    </div>
                </#if>

                <#if lastNameVal?has_content>
                    <div style="display: flex; align-items: center; justify-content: space-between; font-size: 13.5px;">
                        <span style="color: #334155;">
                            <strong>Cognome:</strong> ${lastNameVal}
                        </span>
                    </div>
                </#if>
            </div>
        </#if>

        <#if message?has_content && (message.type != 'warning' || !isAppInitiatedAction??)>
            <div class="alert-error" style="display:block;">
                <span>${kcSanitize(message.summary)?no_esc}</span>
            </div>
        </#if>

        <form id="kc-update-profile-form" action="${url.loginAction}" method="post" class="register-form">
            <#if emailVal?has_content>
                <input type="hidden" id="email" name="email" value="${emailVal}" />
            </#if>

            <#if firstNameVal?has_content>
                <input type="hidden" id="firstName" name="firstName" value="${firstNameVal}" />
            <#else>
                <div class="form-group">
                    <label for="firstName">Nome <span style="font-size: 11px; color: #0284c7; font-weight: 600;">(mancante)</span></label>
                    <input type="text" id="firstName" name="firstName" value="" placeholder="Inserisci il tuo nome" required />
                </div>
            </#if>

            <#if lastNameVal?has_content>
                <input type="hidden" id="lastName" name="lastName" value="${lastNameVal}" />
            <#else>
                <div class="form-group">
                    <label for="lastName">Cognome <span style="font-size: 11px; color: #0284c7; font-weight: 600;">(mancante)</span></label>
                    <input type="text" id="lastName" name="lastName" value="" placeholder="Inserisci il tuo cognome" autofocus required />
                </div>
            </#if>

            <button type="submit" class="btn-submit-register">Continua</button>
        </form>
    </div>

    <div class="powered-by">
        <p class="credits">Provided by CiùIsMeglCheUan</p>
    </div>
</div>
</body>
</html>
