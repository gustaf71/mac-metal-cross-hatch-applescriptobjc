use AppleScript version "2.4"
use scripting additions
use framework "Foundation"
use framework "AppKit"
use framework "CoreImage"

property runArguments : missing value
property hatchKernel : missing value
property sourceImage : missing value
property outputImage : missing value
property imageView : missing value

-- Adjust these values to change the engraving strokes and monochrome look.
property hatchSpacing : 4.5
property strokeWidth : 3.7
property strokeLength : 5.0
property stippleStrength : 0.36
property hatchAngleDegrees : 115.0
property inkStrength : 0.95
property contrast : 1.45
property detailStrength : 1.55
property contourInfluence : 0.95
property toneBlurRadius : 1.8
property paperTone : 0.98
property inkTone : 0.035

on run
    try
        set selectedImageURL to choose file
        if selectedImageURL is missing value then return

        set runArguments to {libraryPath:(POSIX path of (path to desktop as text)) & "ImageCrossHatching.metallib", imageURL:selectedImageURL}
        if my NSThread's isMainThread() as boolean then
            my performDemo:runArguments
        else
            my performSelectorOnMainThread:"performDemo:" withObject:runArguments waitUntilDone:true
        end if
    on error errorMessage number errorNumber
        return "Error: " & errorNumber & ". " & errorMessage
    end try
end run

on applicationShouldTerminateAfterLastWindowClosed:sender
    return true
end applicationShouldTerminateAfterLastWindowClosed:

on performDemo:runArguments
    if (current application's NSThread's isMainThread()) is false then error "Run this script on the main thread."

    set hatchKernel to createKernel(runArguments's libraryPath)
    set sourceImage to current application's CIImage's imageWithContentsOfURL:(runArguments's imageURL)
    if sourceImage is missing value then error "Core Image couldn't open the selected image."

    set gradientSourceImage to makeGrayscaleImage(sourceImage)
    set imageExtent to sourceImage's extent()
    set toneImage to makeToneImage(gradientSourceImage, imageExtent)
    set gradientXImage to makeGradientImage(toneImage, "[-0.125 0 0.125 -0.25 0 0.25 -0.125 0 0.125]")
    set gradientYImage to makeGradientImage(toneImage, "[-0.125 -0.25 -0.125 0 0 0 0.125 0.25 0.125]")
    set angleRadians to hatchAngleDegrees * 0.0174532925
    set outputImage to hatchKernel's applyWithExtent:imageExtent arguments:{sourceImage, toneImage, gradientXImage, gradientYImage, hatchSpacing, strokeWidth, angleRadians, inkStrength, contrast, detailStrength, contourInfluence, strokeLength, stippleStrength, paperTone, inkTone}
    if outputImage is missing value then error "Core Image couldn't apply the image cross-hatching kernel."

    set imageRep to current application's NSCIImageRep's imageRepWithCIImage:outputImage
    if imageRep is missing value then error "AppKit couldn't create an image representation from Core Image."

    set previewSize to imageRep's |size|()
    set previewImage to current application's NSImage's alloc()'s initWithSize:previewSize
    previewImage's addRepresentation:imageRep

    set theApp to current application's NSApplication's sharedApplication()
    theApp's setActivationPolicy:(current application's NSApplicationActivationPolicyRegular)
    theApp's setDelegate:me

    set theWindow to createWindow("Feather-Flow Engraving", 900, 900)
    set contentView to current application's NSView's alloc()'s initWithFrame:(current application's NSMakeRect(0, 0, 900, 900))
    set imageView to createImageView(900, 860)
    imageView's setImage:previewImage
    contentView's addSubview:imageView

    set saveButton to current application's NSButton's alloc()'s initWithFrame:(current application's NSMakeRect(16, 8, 130, 28))
    saveButton's setTitle:"Save PNG..."
    saveButton's setTarget:me
    saveButton's setAction:(current application's NSSelectorFromString("saveImage:"))
    contentView's addSubview:saveButton

    theWindow's setContentView:contentView
    theWindow's performSelector:(current application's NSSelectorFromString("center"))
    theWindow's makeKeyAndOrderFront:(missing value)
    theApp's performSelector:(current application's NSSelectorFromString("run"))
end performDemo:

on makeGrayscaleImage(inputImage)
    set grayFilter to current application's CIFilter's filterWithName:"CIColorControls"
    if grayFilter is missing value then error "Core Image couldn't create the grayscale filter."
    grayFilter's setDefaults()
    grayFilter's setValue_forKey_(inputImage, "inputImage")
    grayFilter's setValue_forKey_(0.0, "inputSaturation")
    set grayImage to grayFilter's valueForKey:"outputImage"
    if grayImage is missing value then error "Core Image couldn't create the grayscale source image."
    return grayImage
end makeGrayscaleImage

on makeGradientImage(inputImage, weightString)
    set gradientFilter to current application's CIFilter's filterWithName:"CIConvolution3X3"
    if gradientFilter is missing value then error "Core Image couldn't create a Sobel gradient filter."
    gradientFilter's setDefaults()
    gradientFilter's setValue_forKey_(inputImage, "inputImage")
    gradientFilter's setValue_forKey_(current application's CIVector's vectorWithString:weightString, "inputWeights")
    gradientFilter's setValue_forKey_(0.5, "inputBias")
    set gradientImage to gradientFilter's valueForKey:"outputImage"
    if gradientImage is missing value then error "Core Image couldn't calculate an image gradient."
    return gradientImage
end makeGradientImage

on makeToneImage(inputImage, imageExtent)
    set blurFilter to current application's CIFilter's filterWithName:"CIGaussianBlur"
    if blurFilter is missing value then error "Core Image couldn't create the tone-blur filter."
    blurFilter's setDefaults()
    blurFilter's setValue_forKey_(inputImage, "inputImage")
    blurFilter's setValue_forKey_(toneBlurRadius, "inputRadius")
    set blurredImage to blurFilter's valueForKey:"outputImage"
    if blurredImage is missing value then error "Core Image couldn't soften the source tones."
    return blurredImage's imageByCroppingToRect:imageExtent
end makeToneImage

on saveImage:sender
    try
        set destinationAlias to choose file name with prompt "Save the engraved image:" default name "feather-flow-engraving.png"
        set outputPath to POSIX path of destinationAlias
        if outputPath does not end with ".png" then set outputPath to outputPath & ".png"

        set bitmapRep to current application's NSBitmapImageRep's alloc()'s initWithCIImage:outputImage
        if bitmapRep is missing value then error "AppKit couldn't prepare the cross-hatched image for saving."
        set pngData to bitmapRep's representationUsingType_properties_(current application's NSBitmapImageFileTypePNG, current application's NSDictionary's dictionary())
        if pngData is missing value then error "AppKit couldn't encode the cross-hatched image as PNG."
        if (pngData's writeToFile_atomically_(outputPath, true)) is false then error "Couldn't write the PNG file to " & outputPath

        display dialog "Saved cross-hatched image to:" & return & outputPath buttons {"OK"} default button 1
    on error errorMessage number errorNumber
        if errorNumber is -128 then return
        display dialog "Couldn't save the cross-hatched image." & return & errorMessage buttons {"OK"} default button 1 with icon stop
    end try
end saveImage:

on createKernel(libraryPath)
    set libraryURL to current application's NSURL's fileURLWithPath:libraryPath
    set libraryData to current application's NSData's dataWithContentsOfURL:libraryURL
    if libraryData is missing value then error "Couldn't read ImageCrossHatching.metallib at " & libraryPath

    set theKernel to current application's CIKernel's kernelWithFunctionName_fromMetalLibraryData_error_("imageCrossHatching", libraryData, missing value)
    if theKernel is missing value then error "Core Image couldn't load the imageCrossHatching function from ImageCrossHatching.metallib."
    return theKernel
end createKernel

on createImageView(width, height)
    set viewFrame to current application's NSMakeRect(0, 40, width, height)
    set theImageView to current application's NSImageView's alloc()'s initWithFrame:viewFrame
    theImageView's setImageScaling:(current application's NSImageScaleProportionallyUpOrDown)
    return theImageView
end createImageView

on createWindow(theTitle, width, height)
    set windowRect to current application's NSMakeRect(0, 0, width, height)
    set styleMask to 11
    set theWindow to current application's NSWindow's alloc()'s initWithContentRect:windowRect styleMask:styleMask backing:(current application's NSBackingStoreBuffered) defer:false
    theWindow's setTitle:theTitle
    return theWindow
end createWindow
