Shader "TFTF/BoardPortrait"
{
    Properties
    {
        _MainTex ("Rarity frame", 2D) = "black" {}
        _SecondTex ("Portrait", 2D) = "black" {}
    }
    SubShader
    {
        Tags { "Queue"="Geometry+1" "RenderType"="Opaque" }
        Cull Off
        Pass
        {
            CGPROGRAM
            #pragma vertex vert_img
            #pragma fragment frag
            #include "UnityCG.cginc"
            sampler2D _MainTex, _SecondTex;
            fixed4 frag(v2f_img i) : SV_Target
            {
                fixed4 frame = tex2D(_MainTex, i.uv);
                fixed3 face = tex2D(_SecondTex, i.uv).rgb;
                return fixed4(lerp(face, frame.rgb, frame.a), 1);
            }
            ENDCG
        }
    }
    Fallback Off
}
