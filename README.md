# Qt AppImage Installer  

An application developed using **Qt Installer Framework** for installing `.appimage` files on Ubuntu.  

## How to Use  

1. Copy your Ubuntu 20.04 and 22.04 AppImage files into:  
`packages/com.mycompany.myapp/data/appImages`

Make sure the files are named exactly as follows:  
- `SimpleApp-Ubuntu_22_04.appimage`  
- `SimpleApp-Ubuntu_20_04.appimage`  

2. Place your application icon (`.png` file) in:  
`packages/com.mycompany.myapp/data`

The file must be named:  
- `myapp.png`  

3. If you have additional data that should be copied to the installation directory, place it inside:  
`packages/com.mycompany.myapp/data/osm`

## Build  

You can use [**binarycreator**](https://doc.qt.io/qtinstallerframework/ifw-tools.html#binarycreator) to generate a `.run` installer file from this source.  
