$groupName = $args[0]

Import-Module activedirectory

$members = Get-AdGroupMember -Identity $groupName

Foreach ($member in $members) {
	echo $member.name
}