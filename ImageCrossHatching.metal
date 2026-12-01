#include <CoreImage/CoreImage.h>

using namespace metal;

float imageFlowStroke(float2 point, float spacing, float angle, float width, float strokeLength) {
    float2 normal = float2(cos(angle), sin(angle));
    float2 tangent = float2(-normal.y, normal.x);
    float along = dot(point, tangent);
    float lineIndex = floor(dot(point, normal) / spacing);
    float wobble = spacing * (
        0.15 * sin(along * 0.015 + lineIndex * 0.53)
        + 0.06 * sin(along * 0.037 - lineIndex * 0.91)
    );
    float projection = dot(point, normal) + wobble;
    float distanceToLine = abs(fract(projection / spacing + 0.5) - 0.5) * spacing;
    float variedWidth = width * (0.78 + 0.30 * sin(along * 0.011 + lineIndex * 0.51));
    float line = 1.0 - smoothstep(variedWidth * 0.5, variedWidth * 0.5 + 0.75, distanceToLine);
    float strokePhase = fract((along + lineIndex * 7.3) / strokeLength);
    float taper = smoothstep(0.0, 0.12, strokePhase) * (1.0 - smoothstep(0.70, 0.90, strokePhase));
    return line * taper;
}

float hash21(float2 point) {
    return fract(sin(dot(point, float2(127.1, 311.7))) * 43758.5453);
}

float imageStipple(float2 point, float darkness) {
    float cellSize = 2.8;
    float2 cell = floor(point / cellSize);
    float2 local = fract(point / cellSize);
    float2 center = float2(hash21(cell), hash21(cell + float2(19.19, 7.77)));
    float radius = 0.24 + 0.18 * hash21(cell + float2(31.7, 11.3));
    float dot = 1.0 - smoothstep(radius, radius + 0.12, distance(local, center));
    float density = smoothstep(0.72, 0.96, darkness) * 0.72;
    return dot * step(1.0 - density, hash21(cell + float2(5.3, 47.1)));
}

float imageLuminance(float4 color) {
    return dot(color.rgb, float3(0.2126, 0.7152, 0.0722));
}

extern "C" float4 imageCrossHatching(
    coreimage::sample_t source,
    coreimage::sample_t toneSource,
    coreimage::sample_t gradientX,
    coreimage::sample_t gradientY,
    float spacing,
    float strokeWidth,
    float hatchAngle,
    float inkStrength,
    float contrast,
    float detailStrength,
    float contourInfluence,
    float strokeLength,
    float stippleStrength,
    float paperTone,
    float inkTone,
    coreimage::destination dest
) {
    float2 pixel = dest.coord();
    float luminance = pow(max(imageLuminance(toneSource), 0.0), 1.0 / 2.2);
    float adjustedLuminance = clamp((luminance - 0.5) * contrast + 0.5, 0.0, 1.0);
    float tonalDarkness = clamp((1.0 - adjustedLuminance) * detailStrength, 0.0, 1.0);
    float originalLuminance = pow(max(imageLuminance(source), 0.0), 1.0 / 2.2);
    float originalInk = 1.0 - originalLuminance;
    float darkness = max(tonalDarkness, originalInk * 0.65);

    float gradientXValue = gradientX.r - 0.5;
    float gradientYValue = gradientY.r - 0.5;
    float gradientMagnitude = length(float2(gradientXValue, gradientYValue));
    float contourAngle = atan2(gradientYValue, gradientXValue) + 1.5707963;
    float angleDelta = atan2(sin(contourAngle - hatchAngle), cos(contourAngle - hatchAngle));
    float contourWeight = contourInfluence * smoothstep(0.002, 0.035, gradientMagnitude);
    float localAngle = hatchAngle + angleDelta * contourWeight;
    float localSpacing = spacing * mix(1.12, 0.68, smoothstep(0.12, 0.92, darkness));

    float firstFlowLayer = imageFlowStroke(pixel, localSpacing, localAngle, strokeWidth, strokeLength)
        * smoothstep(0.03, 0.52, darkness);
    float secondFlowLayer = imageFlowStroke(pixel, localSpacing * 0.72, localAngle + 0.10, strokeWidth * 0.82, strokeLength * 0.74)
        * smoothstep(0.34, 0.78, darkness) * 0.72;
    float stipple = imageStipple(pixel, darkness) * stippleStrength;

    float lineCoverage = clamp(firstFlowLayer * 0.78 + secondFlowLayer * 0.44 + stipple, 0.0, 1.0)
        * inkStrength;
    float tone = mix(paperTone, inkTone, tonalDarkness * 0.28);
    tone = mix(tone, inkTone, lineCoverage);
    tone = mix(tone, inkTone, smoothstep(0.58, 0.92, originalInk) * 0.22);

    return float4(tone, tone, tone, 1.0);
}
