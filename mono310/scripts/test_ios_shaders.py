"""Regression checks for generated iOS shaders, independent of the Unity editor."""
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path


class IosShaders(unittest.TestCase):
    def test_target_switch(self):
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp)

            def generate(*options):
                subprocess.run([sys.executable, Path(__file__).with_name("gen_shaders.py"),
                                out, *options], check=True)
                return {p.name: p.read_text() for p in out.glob("*.shader")}

            default = generate()
            ios = generate("--ios")
            clips = {name for name in default if name.endswith("_SoftClip_.shader")}
            self.assertTrue(clips)
            fonts = {"Hidden_Unlit_Text_SoftClip_.shader", "Hidden_TFTF_Text_SoftClip_.shader"}
            self.assertEqual(ios.keys() - default.keys(), fonts | {"TFTF_BoardPortrait.shader", "TFTF_BoardPath.shader"} | {"Hidden_" + n for n in clips})
            for font in ("Unlit/Text", "TFTF/Text"):
                source = ios["Hidden_" + font.replace("/", "_") + "_SoftClip_.shader"]
                self.assertEqual(source, ios["GUI_Text_Shader_SoftClip_.shader"].replace(
                    "GUI/Text Shader", "Hidden/" + font, 1))
            for name in clips:
                source = ios[name]
                self.assertEqual(ios["Hidden_" + name], source.replace('Shader "', 'Shader "Hidden/', 1))
                self.assertIn("i.vertex.xy * _MainTex_ST.xy + _MainTex_ST.zw", source)
                self.assertIn("(1.0 - abs(i.panel)) * _ClipSharpness.xy", source)
                self.assertIn("i.color.a *= saturate(min(edge.x, edge.y))", source)
                self.assertEqual(source.split("CGPROGRAM")[0].split("Blend ")[-1],
                                 default[name].split("CGPROGRAM")[0].split("Blend ")[-1])
            for key in ("_BoardSurface", "_TftfFrontDepth"):
                self.assertIn(key, ios["TFTF_PbrLite.shader"])
                self.assertNotIn(key, default["TFTF_PbrLite.shader"])
            path = ios["TFTF_BoardPath.shader"]
            self.assertIn("v.color * _Color", path)
            self.assertIn("_UVScroll.xy", path)
            board = ios["TFTF_BoardPortrait.shader"]
            self.assertIn("tex2D(_SecondTex, i.uv)", board)
            self.assertIn("lerp(face, frame.rgb, frame.a)", board)
            bloom = ios["TFTF_Bloom.shader"]
            self.assertIn("max(c.r, max(c.g, c.b))", bloom)
            self.assertIn("gate * (c.a + _BloomParams.y)", bloom)
            self.assertEqual(bloom.count("pre(i.uv"), 4)
            self.assertEqual(generate(), default)


if __name__ == "__main__":
    unittest.main()
