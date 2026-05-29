param([int]$count)

$depts="mkt","sales","tech","hr"
foreach($d in $depts){
    $passText="root@1712"
    if($d -eq "hr"){$passText="root@1712root@1712"}
    $setPass=ConvertTo-SecureString $passText -AsPlainText -Force
    for($i=1;$i -le $count;$i++){
        $name="$d$i"
        if(-not (Get-ADUser -Filter{SameAccountName -eq $name})){
            New-ADUser -Name $name -AccountPassword $setPass -Enabled $true -Path "OU=$d,DC=hcm,DC=local" -ChangePasswordAtLogon $false
            Add-ADGroupMember -Identity $d -Members $name
        }

    }
}