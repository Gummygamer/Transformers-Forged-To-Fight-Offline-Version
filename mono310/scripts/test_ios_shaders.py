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
            self.assertEqual(ios.keys() - default.keys(), {"Hidden_" + n for n in clips})
            for name in clips:
                source = ios[name]
                self.assertEqual(ios["Hidden_" + name], source.replace('Shader "', 'Shader "Hidden/', 1))
                self.assertIn("i.vertex.xy * _MainTex_ST.xy + _MainTex_ST.zw", source)
                self.assertIn("(1.0 - abs(i.panel)) * _ClipSharpness.xy", source)
                self.assertIn("i.color.a *= saturate(min(edge.x, edge.y))", source)
                self.assertEqual(source.split("CGPROGRAM")[0].split("Blend ")[-1],
                                 default[name].split("CGPROGRAM")[0].split("Blend ")[-1])
            bloom = ios["TFTF_Bloom.shader"]
            self.assertIn("max(c.r, max(c.g, c.b))", bloom)
            self.assertIn("gate * (c.a + _BloomParams.y)", bloom)
            self.assertEqual(bloom.count("pre(i.uv"), 4)
            self.assertEqual(generate(), default)


if __name__ == "__main__":
    unittest.main()
