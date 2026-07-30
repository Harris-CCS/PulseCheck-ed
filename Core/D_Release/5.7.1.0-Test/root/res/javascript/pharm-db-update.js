define(function(require) {
    var $ = require("jqueryui");
    var moment = require("moment");
    require("bootstrap")

    function DownloadFile(datafilename, datareleaseDate, dataversion) {
        var data = {
            command: "DownloadFile",
            pharmVendor: bootstrappedData.pharmDataVendor,
            filename: datafilename,
            releaseDate: datareleaseDate,
            version: dataversion
        };

        $.ajax({
            type: "POST",
            data: data,
            url: "/ContentUpdate/api/PharmDBUpdate",
            beforeSend: function (xhr) {
                xhr.setRequestHeader("Authorization", "Basic " + bootstrappedData.encodedUpdateAuth);
            },
            success: function (data) {
                $(".progress-bar").css("width", 16 + "%").attr("aria-valuenow", 16).text("16%");
                UnpackFile();
            },
            error: function (xhr, status, error) {
                DisplayError("Could not download the updates from FTP server.", error);
            }
        });
    }

    function UnpackFile() {
        $("#modalProgressMsg").text("Unpacking the downloaded file...");

        var data = {
            command: "UnpackFile",
            pharmVendor: bootstrappedData.pharmDataVendor
        };

        $.ajax({
            type: "POST",
            data: data,
            url: "/ContentUpdate/api/PharmDBUpdate",
            beforeSend: function (xhr) {
                xhr.setRequestHeader("Authorization", "Basic " + bootstrappedData.encodedUpdateAuth);
            },
            success: function (data) {
                $(".progress-bar").css("width", 32 + "%").attr("aria-valuenow", 32).text("32%");
                PharmDatabaseRestore();
            },
            error: function (xhr, status, error) {
                DisplayError("Could not unpack the downloaded file.", error);
            }
        });
    }

    function PharmDatabaseRestore() {
        $("#modalProgressMsg").text("Loading the new data...");

        var data = {
            command: "PharmDatabaseRestore",
            pharmVendor: bootstrappedData.pharmDataVendor
        };

        $.ajax({
            type: "POST",
            data: data,
            url: "/ContentUpdate/api/PharmDBUpdate",
            beforeSend: function (xhr) {
                xhr.setRequestHeader("Authorization", "Basic " + bootstrappedData.encodedUpdateAuth);
            },
            success: function (data) {
                $(".progress-bar").css("width", 48 + "%").attr("aria-valuenow", 48).text("48%");
                DdsDatabaseRestore();
            },
            error: function (xhr, status, error) {
                DisplayError("Could not restore the pharm database.", error);
            }
        });
    }

    function DdsDatabaseRestore() {
        $("#modalProgressMsg").text("Loading the new data...");

        var data = {
            command: "DdsDatabaseRestore",
            pharmVendor: bootstrappedData.pharmDataVendor
        };

        $.ajax({
            type: "POST",
            data: data,
            url: "/ContentUpdate/api/PharmDBUpdate",
            beforeSend: function (xhr) {
                xhr.setRequestHeader("Authorization", "Basic " + bootstrappedData.encodedUpdateAuth);
            },
            success: function (data) {
                $(".progress-bar").css("width", 64 + "%").attr("aria-valuenow", 64).text("64%");
                CopyLeaflets();
            },
            error: function (xhr, status, error) {
                DisplayError("Could not restore the dds database.", error);
            }
        });
    }

    function CopyLeaflets() {
        $("#modalProgressMsg").text("Loading the new data...");

        var data = {
            command: "CopyLeaflets",
            pharmVendor: bootstrappedData.pharmDataVendor
        };

        $.ajax({
            type: "POST",
            data: data,
            url: "/ContentUpdate/api/PharmDBUpdate",
            beforeSend: function (xhr) {
                xhr.setRequestHeader("Authorization", "Basic " + bootstrappedData.encodedUpdateAuth);
            },
            success: function (data) {
                $(".progress-bar").css("width", 80 + "%").attr("aria-valuenow", 80).text("80%");
                RunPerlScript();
            },
            error: function (xhr, status, error) {
                DisplayError("Could not copy Leaflets.", error);
            }
        });
    }

    function RunPerlScript() {
        $("#modalProgressMsg").text("Loading the new data...");

        var data = {
            command: "PerlScript",
            pharmVendor: bootstrappedData.pharmDataVendor
        };

        $.ajax({
            type: "POST",
            data: data,
            url: "/ContentUpdate/api/PharmDBUpdate",
            beforeSend: function (xhr) {
                xhr.setRequestHeader("Authorization", "Basic " + bootstrappedData.encodedUpdateAuth);
            },
            success: function (data) {
                $(".progress-bar").css("width", 100 + "%").attr("aria-valuenow", 100).text("100%");
                $("#btnCompleted").prop("disabled", false);
                $("#modalTextMsg").html("Success! The upgrade has completed successfully.").prop("disabled", false);
            },
            error: function (xhr, status, error) {
                DisplayError("Problem(s) occurred on the server.", error);
            }
        });
    }
    
    function DisplayError(msg, err) {
      $('#modalProgressMsg').text(msg + " ERROR: " + err);
      $('#modalProgressImg').prop('src', '/res/images/warning.jpg').css('vertical-align', 'middle').css('height', '20px');
      $('.progress').hide();
      $('#btnCompleted').prop('disabled', false).text('OK');
    }

    var AvailUpdatesVM = function(model) {
        var self = this;
        self.filename = model.filename;
        self.releaseDate = moment(model.releaseDate).format("MM/DD/YYYY");
        self.version = model.version;
        self.vendor = model.vendor;
        self.openModal = function (item) {
            $("#progressModal").modal("show");
            setTimeout(DownloadFile(item.filename, item.releaseDate, item.version), 5000);
        };
    };

    var UpdateHistoryVM = function(model) {
        var self = this;
        self.filename = model.filename;
        self.installdate = moment(model.installdate).format("MM/DD/YYYY");
        self.version = model.version;
        self.vendor = model.vendor;
        self.messages = model.messages;
    };

    return {
        AvailUpdatesVM: AvailUpdatesVM,
        UpdateHistoryVM: UpdateHistoryVM
    };
});
