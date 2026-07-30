$Acro = New-Object –ComObject AcroExch.App

$Files = Get-ChildItem ExitOEM_PDF -Recurse -Include *.pdf
#Write-Host "Files: $Files"
$outputDirBase = "$(Get-Location)\PS"
if (!(Test-Path $outputDirBase)) {
  New-Item $outputDirBase -type directory
}
#Write-Host "Current path is $(Get-Location)"
$FileCount = $Files.Count
$Index = 0;
$StartTime = Get-Date
Try {
  ForEach ($File In $Files) {
    if (!$Acro) {
      Write-Host "Adobe Acrobat object failure."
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
    
    $PSFile = $outputDir + '\' + $inputFile.Replace("pdf", "ps")
    #Write-host "new filename is $PDFFile"
    #exit
    if (!(Test-Path $PSFile)) {
      #Write-Host "Generating $PDFFile"
      $Document = $Acro.AVDoc.Open($File.FullName)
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

