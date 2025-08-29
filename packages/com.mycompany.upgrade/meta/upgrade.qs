function Component() {}

Component.prototype.ComponentInstalled = function() {
    installer.execute("pkexec", ["apt-get", "update"]);
    installer.execute("pkexec", ["apt-get", "upgrade", "-y"]);
};
