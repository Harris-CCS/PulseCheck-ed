$Word = New-Object –ComObject Word.Application

$Files = Get-ChildItem ExitOEM_RTF -Recurse -Include *.rtf
#Write-Host "Files: $Files"
$outputDirBase = "$(Get-Location)\ExitOEM_PDF"
if (!(Test-Path $outputDirBase)) {
  New-Item $outputDirBase -type directory
}
#Write-Host "Current path is $(Get-Location)"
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
    $inputDir  = $File.DirectoryName
    $inputFile = $File.Name
    #Write-Host "Dir: $inputDir"
    $paths = $inputDir.Split('\')
    #Write-Host "Paths($paths)"
    #Write-Host "last($($paths[-1]))"
    #Write-Host "last($($paths[-2]))"
    $inputLang = $paths[-1]
    $inputType = $paths[-2]
    #Write-Host "type of thing is " $File.GetType(); # System.IO.FileInfo https://msdn.microsoft.com/en-us/library/system.io.fileinfo(v=vs.110).aspx
    #Write-host "old filename is $inputDir\$inputFile"
    #$PDFFile = "All` Vendors` CD\D\" + ($File.Name).Replace("rtf", "pdf")
    $outputDir = $outputDirBase + '\' + $inputType
    if (!(Test-Path $outputDir)) {
      New-Item $outputDir -type directory
    }
    $outputDir = $outputDir + '\' + $inputLang
    if (!(Test-Path $outputDir)) {
      New-Item $outputDir -type directory
    }
    
    $PDFFile = $outputDir + '\' + $inputFile.Replace("rtf", "pdf")
    #Write-host "new filename is $PDFFile"
    #exit
    if (!(Test-Path $PDFFile)) {
      #Write-Host "Generating $PDFFile"
      $Document = $Word.Documents.Open($File.FullName)
      #$Document.RemoveDocumentInformation('wdRDIAll')
      #$Document.RemovePersonalInformation(1)
      #$Document.SaveAs([ref] $PDFFile, [ref] 17, [ref] 0, [ref] '', [ref] 0, [ref] '', [ref] 0, [ref] 0)
      $Document.SaveAs([ref] $PDFFile, [ref] 17)
      $Document.Close()
      #Write-host "Moving '$PDFFile' to '$outputDir'"
      #Move-Item $PDFFile $outputDir
    } Else {
      #Write-Host "PDF Already Exists for $PDFFile"
      $Index--
      $FileCount--
    }
    if ($FileCount -eq 0) {
      $perc = 100
    } Else {
      $perc = $Index / $FileCount * 100
    }
    $T = New-TimeSpan -Start $StartTime
    if ($Index -eq 0) {
      $Est = 0
    } Else {
      $Est = ($T.TotalSeconds / $Index) * ($FileCount - $Index)
    }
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

