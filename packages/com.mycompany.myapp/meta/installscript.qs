function Component() {}

/* ---------------- helpers ---------------- */
function sh(cmd) {
    var r = installer.execute("/bin/bash", ["-lc", cmd]);
    var code = (r && r.length > 0) ? r[0] : 1;
    var out  = (r && r.length > 1) ? String(r[1]) : "";
    var err  = (r && r.length > 2) ? String(r[2]) : "";
    return [code, out, err];
}
function extractVersionNumber(s) {
    s = (s || "").trim();
    var m = s.match(/(\d+\.\d+)/);   // e.g. 22.04
    return m ? m[1] : "";
}
function detectUbuntuVersion() {
    try {
        var pt = (systemInfo.productType || "").toLowerCase();
        var pv = (systemInfo.productVersion || "");
        var pn = (systemInfo.prettyProductName || "").toLowerCase();
        if (pt.indexOf("ubuntu") !== -1 || pn.indexOf("ubuntu") !== -1) {
            var v1 = extractVersionNumber(pv) || extractVersionNumber(pn);
            if (v1) return v1;
        }
    } catch (e) { console.log("systemInfo failed:", e); }
    var r2 = sh("if [ -r /etc/os-release ]; then . /etc/os-release; printf '%s' \"${VERSION_ID:-}\"; fi");
    if (r2[0] === 0) {
        var v2 = extractVersionNumber(r2[1].replace(/\"/g, ""));
        if (v2) return v2;
    }
    var r3 = sh("if [ -x /usr/bin/lsb_release ]; then /usr/bin/lsb_release -rs; fi");
    if (r3[0] === 0) {
        var v3 = extractVersionNumber(r3[1]);
        if (v3) return v3;
    }
    return "";
}
function hidePages() {
    installer.setDefaultPageVisible(QInstaller.TargetDirectory, false);
    installer.setDefaultPageVisible(QInstaller.ComponentSelection, false);
    installer.setDefaultPageVisible(QInstaller.ReadyForInstallation, false);
    installer.setDefaultPageVisible(QInstaller.StartMenuSelection, false);
    installer.setDefaultPageVisible(QInstaller.PerformInstallation, false);
    installer.setDefaultPageVisible(QInstaller.LicenseCheck, false);
}

/* ---------------- main ---------------- */
Component.prototype.createOperations = function() {
    component.createOperations();

    var sudoUser = installer.environmentVariable("SUDO_USER");
    var home     = sudoUser ? ("/home/" + sudoUser) : installer.value("HomeDir");
    var pionDir  = home + "/.pioneerui";
    var target   = installer.value("TargetDir");

    // In IFW, package data is extracted directly under TargetDir
    var dataSrc      = target;                 // everything is here
    var appImagesDir = target + "/appImages";  // both AppImages live here

    // 1) Detect Ubuntu version
    var ubuntuVersion = detectUbuntuVersion();
    console.log("Ubuntu detected version:", ubuntuVersion);
    component.addOperation(
        "Execute",
        ["bash", "-lc",
         "mkdir -p \"" + pionDir + "\" && " +
         "echo 'Ubuntu detected version: " + ubuntuVersion.replace(/"/g, '\\"') + "' && " +
         "printf '%s\\n' 'Ubuntu detected version: " + ubuntuVersion.replace(/"/g, '\\"') +
         "' >> \"" + pionDir + "/install.log\""
        ]
    );

    var versionNum = parseFloat(ubuntuVersion);
    if (isNaN(versionNum)) {
        hidePages();
        QMessageBox.critical(
            "Ubuntu Version Detection Failed",
            "Could not detect Ubuntu version.\n\n" +
            "Please check in a terminal:\n" +
            "  cat /etc/os-release | grep VERSION_ID\n" +
            "  test -x /usr/bin/lsb_release && /usr/bin/lsb_release -rs\n"
        );
        installer.gui.clickButton(buttons.RejectButton);
        return;
    }

    // 2) Keep your elevated update/upgrade & installs
    component.addElevatedOperation(
        "Execute",
        ["bash", "-lc",
         "echo '[sudo] Updating package lists...' && apt-get update && " +
         "echo '[sudo] Upgrading packages (this may take a while)...' && " +
         "DEBIAN_FRONTEND=noninteractive apt-get -y upgrade"
        ]
    );
    component.addElevatedOperation(
        "Execute",
        ["bash", "-lc",
         "echo '[sudo] Installing required packages...' && " +
         "DEBIAN_FRONTEND=noninteractive apt-get install -y " +
         "net-tools dnsutils build-essential make libfuse2 curl libssl-dev lsb-release"
                  ]
              );

              // 3) Copy everything from TargetDir to ~/.pioneerui EXCEPT appImages/
              component.addOperation(
                  "Execute",
                  ["bash", "-lc",
                   "mkdir -p \"" + pionDir + "\" && " +
                   "if [ -d \"" + dataSrc + "\" ]; then " +
                   "  find \"" + dataSrc + "\" -mindepth 1 -maxdepth 1 ! -name 'appImages' -exec cp -a {} \"" + pionDir + "/\" \\; ; " +
                   "fi && " +
                   "echo 'Copied contents (excluding appImages/) to " + pionDir.replace(/"/g, '\\"') + "'"
                  ]
              );

              // 4) Choose ONLY the required AppImage from TargetDir/appImages/
              var appImageName = (versionNum >= 22.04) ? "App-Ubuntu_22_04.AppImage" : "App-Ubuntu_20_04.AppImage";
              var appImageSrc  = appImagesDir + "/" + appImageName;
              var appImageDst  = pionDir + "/PioneerUI.AppImage";

              component.addOperation(
                  "Execute",
                  ["bash", "-lc",
                   "echo 'Selected AppImage: " + appImageSrc.replace(/"/g, '\\"') + "' && " +
                   "if [ ! -f \"" + appImageSrc + "\" ]; then " +
                   "  echo 'ERROR: AppImage not found at: " + appImageSrc.replace(/"/g, '\\"') + "' >&2; exit 2; " +
                   "fi && " +
                   "install -m 0755 \"" + appImageSrc + "\" \"" + appImageDst + "\" && " +
                   "echo 'Copied AppImage to: " + appImageDst.replace(/"/g, '\\"') + "'"
                  ],
                  "UNDOEXECUTE",
                  ["bash", "-lc", "rm -f \"" + appImageDst + "\""]
              );

              // 5) Desktop & App-menu shortcuts (icon lives under ~/.pioneerui)
              var desktopEntry =
                  "[Desktop Entry]\n" +
                  "Type=Application\n" +
                  "Exec=" + appImageDst + "\n" +
                  "Icon=" + pionDir + "/myapp.png\n" +
                  "Name=PioneerUI\n" +
                  "Categories=Utility;Application;\n" +
                  "Terminal=false\n";

              function addShortcutWithUndo(path, content) {
                  component.addOperation(
                      "Execute",
                      ["bash", "-lc",
                       "echo \"" + content.replace(/"/g, '\\"') + "\" > \"" + path + "\" && " +
                       "chmod +x \"" + path + "\" && " +
                       "(gio set \"" + path + "\" metadata::trusted true 2>/dev/null || true) && " +
                       "echo 'Created shortcut: " + path.replace(/"/g, '\\"') + "'"
                      ],
                      "UNDOEXECUTE",
                      ["bash", "-lc", "rm -f \"" + path + "\""]
                  );
              }
              addShortcutWithUndo(home + "/.local/share/applications/pioneerui.desktop", desktopEntry);
              addShortcutWithUndo(home + "/Desktop/pioneerui.desktop", desktopEntry);

              // 6) Final log line
              component.addOperation(
                  "Execute",
                  ["bash", "-lc",
                   "printf '%s\\n%s\\n' 'AppImage src: " + appImageSrc.replace(/"/g, '\\"') +
                   "' 'AppImage dst: " + appImageDst.replace(/"/g, '\\"') +
                   "' >> \"" + pionDir + "/install.log\" && " +
                   "echo 'Installation steps completed.'"
                  ]
              );
          };
