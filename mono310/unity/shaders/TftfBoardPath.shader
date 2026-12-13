Shader "TFTF/BoardPath"
{
    Properties
    {
        _MainTex ("Path atlas", 2D) = "white" {}
        _Color ("Tint", Color) = (1,1,1,1)
        _UVScroll ("Scroll", Vector) = (0,-1,0,0)
    }
    SubShader
    {
        Tags { "Queue"="Transparent+100" "RenderType"="Transparent" }
        Cull Off ZWrite Off Blend SrcAlpha OneMinusSrcAlpha
        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
            sampler2D _MainTex;
            fixed4 _Color;
            float4 _UVScroll;
            struct vertex { float4 pos : POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };
            struct varyingData { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };
            varyingData vert(vertex v)
            {
                varyingData o;
                o.pos = UnityObjectToClipPos(v.pos);
                o.uv = v.uv + frac(_Time.y * _UVScroll.xy);
                o.color = v.color * _Color;
                return o;
            }
            fixed4 frag(varyingData i) : SV_Target
            {
                return tex2D(_MainTex, i.uv) * i.color;
            }
            ENDCG
        }
    }
    Fallback Off
}
