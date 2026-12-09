<#assign displayName = (user.firstName?has_content)?then(user.firstName, (user.username!'utente'))>
${msg("emailVerificationHeading")}
========================================

${msg("emailVerificationIntro", displayName)}

${msg("emailVerificationBody")}

${link}

${msg("emailVerificationExpiry", linkExpirationFormatter(linkExpiration))}

${msg("emailVerificationIgnore")}

--
${msg("emailFooter")}