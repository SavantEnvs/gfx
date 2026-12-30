// Linux stand-in for <d3d12.h>: only the declarations gfx.h needs so that gfx_scene.cpp compiles.
#pragma once
#include "dxgi1_6.h"
struct ID3D12CommandQueue; struct ID3D12Device; struct ID3D12GraphicsCommandList; struct ID3D12PipelineState;
struct ID3D12Resource; struct ID3D12RootSignature;
typedef int D3D12_BLEND; typedef int D3D12_BLEND_OP; typedef int D3D12_COMPARISON_FUNC; typedef int D3D12_CULL_MODE;
typedef int D3D12_DEPTH_WRITE_MASK; typedef int D3D12_FILL_MODE; typedef int D3D12_FILTER;
typedef int D3D12_PRIMITIVE_TOPOLOGY_TYPE; typedef int D3D12_RESOURCE_FLAGS; typedef int D3D12_RESOURCE_STATES;
typedef int D3D12_TEXTURE_ADDRESS_MODE;
enum { D3D12_REQ_MIP_LEVELS = 15, D3D12_RESOURCE_FLAG_NONE = 0, D3D12_TEXTURE_ADDRESS_MODE_CLAMP = 3,
       D3D12_RESOURCE_STATE_PIXEL_SHADER_RESOURCE = 0x80, D3D12_RESOURCE_STATE_RAYTRACING_ACCELERATION_STRUCTURE = 0x400000 };
struct D3D12_DISPATCH_ARGUMENTS { uint32_t ThreadGroupCountX, ThreadGroupCountY, ThreadGroupCountZ; };
struct D3D12_DISPATCH_MESH_ARGUMENTS { uint32_t ThreadGroupCountX, ThreadGroupCountY, ThreadGroupCountZ; };
struct D3D12_DRAW_ARGUMENTS { uint32_t VertexCountPerInstance, InstanceCount, StartVertexLocation, StartInstanceLocation; };
struct D3D12_DRAW_INDEXED_ARGUMENTS { uint32_t IndexCountPerInstance, InstanceCount, StartIndexLocation; int32_t BaseVertexLocation; uint32_t StartInstanceLocation; };
struct D3D12_GPU_VIRTUAL_ADDRESS_RANGE { uint64_t StartAddress, SizeInBytes; };
struct D3D12_GPU_VIRTUAL_ADDRESS_RANGE_AND_STRIDE { uint64_t StartAddress, SizeInBytes, StrideInBytes; };
struct D3D12_DISPATCH_RAYS_DESC { D3D12_GPU_VIRTUAL_ADDRESS_RANGE RayGenerationShaderRecord; D3D12_GPU_VIRTUAL_ADDRESS_RANGE_AND_STRIDE MissShaderTable, HitGroupTable, CallableShaderTable; uint32_t Width, Height, Depth; };
