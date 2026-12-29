# SPDX-License-Identifier: GPL-2.0-or-later
"""Expose Kernarium's contiguous capture buffers through the V4L2 single-plane API."""
from pathlib import Path
p=Path('drivers/media/virtio/virtio_video_camera.c')
s=p.read_text()
assert 'pix->num_planes = 1;' in s and s.count('format->fmt.pix_mp = f->pix;')==2
s=s.replace('VIDEO_CAPTURE_MPLANE','VIDEO_CAPTURE').replace('_fmt_vid_cap_mplane = cam_', '_fmt_vid_cap = cam_')
i=s.index('static int cam_g_fmt(')
s=s[:i]+'''
static void ih_export(struct v4l2_format *fmt, const struct v4l2_pix_format_mplane *src)
{
    struct v4l2_pix_format out = {
        .width = src->width, .height = src->height,
        .pixelformat = src->pixelformat, .field = src->field,
        .bytesperline = src->plane_fmt[0].bytesperline,
        .sizeimage = src->plane_fmt[0].sizeimage,
        .colorspace = src->colorspace, .xfer_func = src->xfer_func,
        .ycbcr_enc = src->ycbcr_enc, .quantization = src->quantization,
    };
    fmt->fmt.pix = out;
}

static struct v4l2_pix_format_mplane ih_import(const struct v4l2_format *fmt)
{
    struct v4l2_pix_format_mplane pix = {
        .width = fmt->fmt.pix.width, .height = fmt->fmt.pix.height,
        .pixelformat = fmt->fmt.pix.pixelformat,
    };
    return pix;
}

'''+s[i:]
s=s.replace('format->fmt.pix_mp = f->pix;', 'ih_export(format, &f->pix);')
s=s.replace('cam_try_pix(f->cam, &format->fmt.pix_mp);', '''struct v4l2_pix_format_mplane pix = ih_import(format);
    cam_try_pix(f->cam, &pix);
    ih_export(format, &pix);''')
s=s.replace('pix = format->fmt.pix_mp;', 'pix = ih_import(format);')
assert 'format->fmt.pix_mp' not in s
# The Oniro USB camera HDI selects its capture adapter by V4L2 driver name.
s=s.replace("strscpy(cap->driver, DRIVER_NAME,", 'strscpy(cap->driver, "uvcvideo",')
# The paired host adapter packs NV12 to YUYV before scatter/gather delivery.
s=s.replace('V4L2_PIX_FMT_NV12', 'V4L2_PIX_FMT_YUYV')
s=s.replace('stride = ALIGN(width, 16);\n\t\tsize = (u64)stride * (height + height / 2);',
            'stride = width * 2;\n\t\tsize = (u64)stride * height;')
assert 'stride = width * 2;' in s
s=s.replace('if (low == high) {', 'if (low <= high) {\n\t\tlow = clamp_t(u32, 30, low, high);')
p.write_text(s)
