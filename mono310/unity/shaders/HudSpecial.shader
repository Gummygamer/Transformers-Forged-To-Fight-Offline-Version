// Replacement for the fight HUD special-meter segment shader (EBG/UI/HudSpecial). Rewritten from the behaviour of the
// 3.1.0 shader: each segment is a textureless parallelogram (UIVectorArt, uv.x 0..1 across it) whose vertex alpha is
// how full it is and whose vertex rgb is the meter colour. The filled part is the meter colour times the fill colour
// (the full colour once the segment is full); the rest is the translucent grey background, so empty segments show.
// Defaults are the values of the game's SpecialBar material.
Shader "EBG/UI/HudSpecial"
{
    Properties
    {
        _MainTex ("Unused", 2D) = "white" {}
        _FillColor ("Fill Color", Color) = (0.75, 0.75, 0.75, 0.634)
        _FullColor ("Full Color", Color) = (1, 1, 1, 0.828)
        _BackgroundColor ("Background Color", Color) = (0.4706, 0.4706, 0.4706, 0.591)
    }
    SubShader
    {
        LOD 100
        Tags { "Queue"="Transparent" "IgnoreProjector"="True" "RenderType"="Transparent" }
        Cull Off Lighting Off ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha
        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
            struct appdata_t { float4 vertex : POSITION; fixed4 color : COLOR; float2 uv : TEXCOORD0; };
            struct v2f { float4 vertex : SV_POSITION; fixed4 color : COLOR; float2 uv : TEXCOORD0; };
            fixed4 _FillColor, _FullColor, _BackgroundColor;
            v2f vert(appdata_t i)
            {
                v2f o;
                o.vertex = UnityObjectToClipPos(i.vertex);
                o.color = i.color;
                o.uv = i.uv;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target
            {
                fixed4 fill = lerp(_FillColor, _FullColor, step(1.0, i.color.a)) * fixed4(i.color.rgb, 1);
                return lerp(fill, _BackgroundColor, step(i.color.a, i.uv.x));
            }
            ENDCG
        }
    }
    Fallback Off
}
