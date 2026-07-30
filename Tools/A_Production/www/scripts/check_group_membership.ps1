Import-Module activedirectory

$name = $args[0]
$groupName = $args[1]


$members = Get-AdGroupMember -Identity $groupName

$membership = 0;

Foreach ($member in $members) {
	if ($member.name -eq $name) {
    $membership = 1;
    break;
	}
}



echo $membership;