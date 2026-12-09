// Replacement for the special button's ready glow (EBG/UI/HudSpecialGlow), rewritten from the behaviour of the 3.1.0
// shader: the glow texture scrolls upwards at _PulseRate, tinted by the vertex colour, and fades out towards the top
// (alpha times 1 - uv.y). Without the game's glow texture the default white still gives the fading tint.
Shader "EBG/UI/HudSpecialGlow"
{
    Properties
    {
        _MainTex ("Unused", 2D) = "white" {}
        _GlowTex ("Glow", 2D) = "white" {}
        _PulseRate ("Pulse Rate", Float) = 1.5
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
            sampler2D _GlowTex;
            float _PulseRate;
            v2f vert(appdata_t i)
            {
                v2f o;
                o.vertex = UnityObjectToClipPos(i.vertex);
                o.color = fixed4(i.color.rgb, i.color.a * (1.0 - i.uv.y));
                o.uv = i.uv;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target
            {
                return tex2D(_GlowTex, float2(i.uv.x, i.uv.y - _Time.y * _PulseRate)) * i.color;
            }
            ENDCG
        }
    }
    Fallback Off
}
