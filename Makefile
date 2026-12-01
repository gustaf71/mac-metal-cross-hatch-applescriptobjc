SDK := macosx
BUILD_DIR := build
METAL := xcrun -sdk $(SDK) metal
METALLIB := xcrun -sdk $(SDK) metallib
IMAGE_CROSS_HATCHING_AIR_FILE := $(BUILD_DIR)/ImageCrossHatching.air
IMAGE_CROSS_HATCHING_METALLIB_FILE := $(BUILD_DIR)/ImageCrossHatching.metallib

.PHONY: all run run-image-cross-hatching clean

all: $(METALLIB_FILE)

$(BUILD_DIR):
	mkdir -p "$@"

image-cross-hatching: $(IMAGE_CROSS_HATCHING_METALLIB_FILE)

$(IMAGE_CROSS_HATCHING_AIR_FILE): ImageCrossHatching.metal | $(BUILD_DIR)
	$(METAL) -fcikernel -c "$<" -o "$@"

$(IMAGE_CROSS_HATCHING_METALLIB_FILE): $(IMAGE_CROSS_HATCHING_AIR_FILE)
	$(METALLIB) --cikernel "$<" -o "$@"

run-image-cross-hatching: $(IMAGE_CROSS_HATCHING_METALLIB_FILE)
	cp "$(IMAGE_CROSS_HATCHING_METALLIB_FILE)" "$(HOME)/Desktop/ImageCrossHatching.metallib"
	osascript coreimage_image_cross_hatching.applescript

clean:
	rm -f "$(IMAGE_CROSS_HATCHING_AIR_FILE)" "$(IMAGE_CROSS_HATCHING_METALLIB_FILE)"
	rm -f "$(HOME)/Desktop/ImageCrossHatching.metallib"
