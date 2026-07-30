$Word = New-Object –ComObject Word.Application

$Files = Get-ChildItem "RTF\*.rtf"

$FileCount = $Files.Count
$Index = 0;
$StartTime = Get-Date
Try {
  ForEach ($File In $Files) {
    if (!$Word) {
      Write-Host "MSWord object failure."
      exit
    }
    $Index++
    $PDFFile = ($File.Fullname).Replace("rtf", "pdf")
    $PDFFile = ($PDFFile).Replace("\RTF\", "\PDF\")
    
    if (!(Test-Path $PDFFile)) {
      #Write-Host "Generating $PDFFile"
      $Document = $Word.Documents.Open($File.FullName)
      $Document.SaveAs([ref] $PDFFile, [ref] 17)
      $Document.Close()
    } Else {
      #Write-Host "PDF Already Exists for $PDFFile"
    }
    
    $perc = $Index / $FileCount * 100
    $T = New-TimeSpan -Start $StartTime
    $Est = ($T.TotalSeconds / $Index) * ($FileCount - $Index)
    $ShortName = $File.Name
    Write-Progress -Activity "Converting RTF to PDF" -Status "$Index / $FileCount - $ShortName" -PercentComplete $perc -SecondsRemaining $Est
  }
}
Catch {
  $ErrorMessage = $_.Exception.Message
  $FailedItem = $_.Exception.ItemName
  Write-Host "Failed on $FailedItem. Error: $ErrorMessage"
  Break
}
Finally {
  $Word.Quit()  # Tell Word to go away
  $foo = [System.Runtime.Interopservices.Marshal]::ReleaseComObject($Word) # really terminate Word
  Remove-Variable Word
}

Write-Host "Done."

