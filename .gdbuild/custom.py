openxr = "no"  # OpenXR Virtual and Augmented Reality runtime support.
# custom.py for Godot 4.x SCons build
# Optimized size, speed, and disabled unused modules/features

# Target configurations
optimize = "speed"  # Optimize for size (use "speed" for absolute performance, but "size" reduces binary size dramatically)
debug_symbols = "no"
lto = "full"  # Link-time optimization (highly recommended)
production = "yes"  # Enable production optimizations
disable_path_overrides = "no" # Allow loading PCK files from working directory

# General features setup
deprecated = "no"          # Disable deprecated APIs
disable_3d = "no"          # Keep 3D enabled for Jolt Physics and 3D scenes
disable_advanced_gui = "no"# Keep advanced GUI enabled as project uses custom UI controls
vulkan = "yes"  # Disable Vulkan (project uses Compatibility / GL Compatibility renderer)
openxr = "no"              # Disable VR/XR

# Disable unused modules
module_arkit_enabled = "no"
module_assimp_enabled = "no"
module_astcenc_enabled = "no"
module_basis_universal_enabled = "no"
module_bmp_enabled = "no"
module_camera_enabled = "no"
module_cvtt_enabled = "no"
module_dds_enabled = "no"
module_denoise_enabled = "no"
module_gltf_enabled = "no"
module_gridmap_enabled = "no"
module_hdr_enabled = "no"
module_jsonrpc_enabled = "no"
module_lightmapper_rd_enabled = "no"
module_meshoptimizer_enabled = "no"
module_mobile_vr_enabled = "no"
module_noise_enabled = "yes"
module_openxr_enabled = "no"
module_raycast_enabled = "no"
module_squish_enabled = "no"
module_svg_enabled = "no"
module_tga_enabled = "no"
module_theora_enabled = "no"
module_tinyexr_enabled = "yes"
module_upnp_enabled = "no"
module_vhacd_enabled = "no"
module_webrtc_enabled = "no"
module_websocket_enabled = "no"

# Keep critical modules enabled
module_enet_enabled = "yes"         # Needed for high-level multiplayer
module_mbedtls_enabled = "yes"      # CRITICAL: Needed for HTTPS/Firebase requests
module_multiplayer_enabled = "yes"  # CRITICAL: Needed for EOS / network sync
module_regex_enabled = "yes"        # Recommended
module_text_server_adv_enabled = "yes" # Advanced text/font rendering
module_vorbis_enabled = "yes"       # Recommended for audio
module_ogg_enabled = "yes"          # Recommended for audio
module_webp_enabled = "yes"         # Recommended for textures
d3d12 = "no"
opengl3 = "no"
