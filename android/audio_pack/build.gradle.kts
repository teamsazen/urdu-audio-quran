// The 114 narrated surahs, shipped with the app as an install-time asset pack.
// They are too large for the base module (Play limits it to 200 MB), and
// install-time packs still arrive with the install, so playback stays offline.
// src/main/assets/audio is a symlink to the repo's audio/ folder.
plugins {
    id("com.android.asset-pack")
}

assetPack {
    packName.set("audio_pack")
    dynamicDelivery {
        deliveryType.set("install-time")
    }
}
