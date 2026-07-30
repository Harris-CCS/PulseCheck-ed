$strName = $args[0]
$groupName = $args[1]
$username = $args[2]
$password = $args[3]


Import-Module activedirectory
$secstr = New-Object -TypeName System.Security.SecureString
$password.ToCharArray() | ForEach-Object {$secstr.AppendChar($_)}

$credential = new-object -typename System.Management.Automation.PSCredential -argumentlist $username, $secstr

Remove-ADGroupMember -Identity $groupName -Member $strName -Credential $credential -Confirm $false
