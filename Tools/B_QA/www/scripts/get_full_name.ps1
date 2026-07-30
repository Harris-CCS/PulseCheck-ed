$strName = $args[0]

Import-Module activedirectory

echo (Get-ADUser $strName -Property DisplayName).DisplayName