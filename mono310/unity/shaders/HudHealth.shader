// Replacement for the fight HUD health bar shader (the original cannot be recovered from the rip).
// The bar is a textureless parallelogram (UIVectorArt) whose uv.x runs 0..1 across it, parallel to its slanted
// ends, and whose vertex colour carries the state (HudHealthBar):
//   a = remaining health (0..1), g = trailing "recent damage" amount (0..1), r = hit flash (0..1).
// Look matched to footage of the live game: the health fills from the portrait end (uv.x = 1) as a blue gradient
// that brightens to a pale cyan towards its front, the damage just taken is a solid red block behind the front,
// and the lost part is a dark translucent grey. Every edge follows the bar's slant because it is cut along uv.x.
Shader "TFTF/HudHealth"
{
    Properties
    {
        _MainTex ("Unused", 2D) = "white" {}
        _HealthBack ("Health colour at the portrait end", Color) = (0.08, 0.42, 0.74, 1)
        _HealthFront ("Health colour at its front", Color) = (0.78, 0.95, 1.0, 1)
        _Damage ("Damage trail colour", Color) = (0.96, 0.04, 0.04, 1)
        _Empty ("Lost health colour", Color) = (0.11, 0.12, 0.14, 0.85)
    }
    SubShader
    {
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
            fixed4 _HealthBack, _HealthFront, _Damage, _Empty;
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
                float fromPortrait = 1.0 - i.uv.x;       // 0 at the portrait end, 1 at the far end
                float health = i.color.a;
                if (health <= 0.001 && i.color.g <= 0.001 && i.color.r <= 0.001) return fixed4(0, 0, 0, 0);
                float trail = max(i.color.g, health);
                fixed4 c;
                if (fromPortrait <= health)
                {
                    float t = saturate(fromPortrait / max(health, 0.001));
                    c.rgb = lerp(_HealthBack.rgb, _HealthFront.rgb, t * t);
                    // faint brushed streaks and a lighter top edge, as on the original bar
                    c.rgb *= 0.97 + 0.03 * sin(i.uv.y * 40.0) + 0.08 * smoothstep(0.6, 1.0, i.uv.y);
                    c.a = 1.0;
                }
                else if (fromPortrait <= trail)
                    c = _Damage;
                else
                    c = _Empty;
                c.rgb = lerp(c.rgb, fixed3(1, 1, 1), saturate(i.color.r) * step(fromPortrait, trail) * 0.8);
                return c;
            }
            ENDCG
        }
    }
    Fallback Off
}
