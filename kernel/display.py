# SPDX-License-Identifier: GPL-2.0-only
from pathlib import Path
vk=Path('drivers/gpu/drm/vkms')
p=vk/'vkms_connector.c'
s=p.read_text()
a=s.index('\t/* Use the default modes')
b=s.index('\treturn count;',a)
s=s[:a]+'''	struct drm_display_mode *mode;
	mode = drm_cvt_mode(connector->dev, 720, 1568, 60, false, false, false);
	if (!mode)
		return 0;
	mode->type |= DRM_MODE_TYPE_PREFERRED | DRM_MODE_TYPE_DRIVER;
	drm_mode_probed_add(connector, mode);
	count = 1;
'''+s[b:]
p.write_text(s)
p=vk/'vkms_plane.c'
s=p.read_text().replace('static const u32 vkms_formats[]', '''/* The signed host copies the primary plane before its vmap is released. */
extern void ih_scanout(const void *, u32, u32, u32, u32);
static const u32 vkms_formats[]''')
a='frame_info->rotation = new_state->rotation;'
s=s.replace(a,a+'''
	if (plane->type == DRM_PLANE_TYPE_PRIMARY &&
	    !frame_info->map[0].is_iomem && frame_info->map[0].vaddr &&
	    (fmt == DRM_FORMAT_ARGB8888 || fmt == DRM_FORMAT_XRGB8888 ||
	     fmt == DRM_FORMAT_ABGR8888 || fmt == DRM_FORMAT_XBGR8888))
		ih_scanout(frame_info->map[0].vaddr, fb->width, fb->height,
			   fb->pitches[0], fmt == DRM_FORMAT_ABGR8888 || fmt == DRM_FORMAT_XBGR8888);
''')
p.write_text(s)
