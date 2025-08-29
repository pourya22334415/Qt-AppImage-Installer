TEMPLATE    = aux
CONFIG     += qt_ifw
QTIFW_CONFIG   = config/config.xml
QTIFW_PACKAGES = packages

DISTFILES += \
    config/config.xml \
    config/styles.qss \
    packages/com.mycompany.myapp/meta/installscript.qs \
    packages/com.mycompany.myapp/meta/package.xml \
    packages/com.mycompany.upgrade/meta/package.xml \
    packages/com.mycompany.upgrade/meta/upgrade.qs
