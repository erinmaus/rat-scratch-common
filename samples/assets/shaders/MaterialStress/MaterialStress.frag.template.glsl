#include "@Pipeline/Common/Types/Materials.common.glsl"
#include "@Pipeline/Common/Buffers/Materials.common.glsl"
#include "@Pipeline/Common/Textures/Sample.common.glsl"

void ratApplyFragmentMaterial(in RatScratchPipelineFragmentInput fragmentInput,
                              inout RatScratchPipelineFragmentOutput fragmentOutput)
{
    RatScratch<%- materialName -%>MaterialProperties materialProperties;
    ratGet<%- materialName -%>MaterialProperties(rat_MaterialInstances[fragmentInput.materialInstance].propertyIndexCount.x,
                                  materialProperties);
    vec2 stressCoordinate = fragmentInput.textureCoordinate;
    vec4 stressColor = vec4(0.0);
    float stressIterationCount = materialProperties.stressIterations;
    for (int stressIndex = 0; stressIndex < int(stressIterationCount + 0.5); stressIndex++)
    {
        float stressStep = float(stressIndex);
<% for sampleIndex = 1, #recipe.matrices do
	local matrix = formatMat2(recipe.matrices[sampleIndex])
	local offset = recipe.offsets[sampleIndex]
	local step = recipe.steps[sampleIndex] -%>
        vec2 stressCoordinate<%- sampleIndex -%> = <%- matrix -%> * stressCoordinate + vec2(<%- formatNumber(offset[1]) -%>, <%- formatNumber(offset[2]) -%>) + vec2(<%- formatNumber(step[1]) -%>, <%- formatNumber(step[2]) -%>) * stressStep;
        vec4 stressValue<%- sampleIndex -%> = ratSampleTexture(materialProperties.stressTexture, stressCoordinate<%- sampleIndex -%>);
        stressColor += stressValue<%- sampleIndex -%>.<%- recipe.swizzles[sampleIndex] -%> * vec4(<%- formatNumber(recipe.weights[sampleIndex]) -%>);
<% end -%>
    }
    stressColor /= max(stressIterationCount, 1.0);
    fragmentOutput.albedo = vec4(stressColor.rgb * vec3(<%- formatNumber(recipe.tint[1]) -%>, <%- formatNumber(recipe.tint[2]) -%>, <%- formatNumber(recipe.tint[3]) -%>), 1.0);
    fragmentOutput.normal = normalize(fragmentInput.normal);
    fragmentOutput.roughness = <%- formatNumber(recipe.roughness) -%>;
    fragmentOutput.metal = <%- formatNumber(recipe.metal) -%>;
    fragmentOutput.occlusion = 1.0;
    fragmentOutput.emissive = vec3(0.0);
    fragmentOutput.fluorescence = vec3(0.0);
}
