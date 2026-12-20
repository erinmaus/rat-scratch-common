void ratBuildVertexOutput(in RatScratchPipelineVertex vertex, in RatScratchPipelineDraw draw,
						  in RatScratchPipelineCamera camera, inout RatScratchPipelineVertexOutput result)
{
	result.textureCoordinate = vertex.textureCoordinate;
}
