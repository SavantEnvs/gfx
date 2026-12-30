// Linux replacement for gfx_core.cpp (the logging half of gfx's core). Upstream formats every message by running
// vsnprintf() twice over ONE va_list, which is fine for Win64's pointer-style va_list but undefined on x86-64
// SysV (the second pass reads an exhausted list). Same messages and callback API, with va_copy.
#include "gfx_core.h"

#include <cstdio>
#include <cstring>
#include <vector>

static GfxMessageCallback userMessageCallback;

void gfxMessageSetCallback(GfxMessageCallback callback)
{
    userMessageCallback = callback;
}

char const *gfxResultGetString(GfxResult result)
{
    switch(result)
    {
    case kGfxResult_NoError:            return "No error";
    case kGfxResult_InvalidParameter:   return "Invalid parameter";
    case kGfxResult_InvalidOperation:   return "Invalid operation";
    case kGfxResult_OutOfMemory:        return "Out of memory";
    case kGfxResult_InternalError:      return "Internal error";
    case kGfxResult_DeviceError:        return "Device error";
    default:                            break;
    }
    return "Unknown error";
}

static void Output(char const *prefix, char const *file_name, uint32_t line_number, char const *format, va_list args)
{
    va_list copy;
    va_copy(copy, args);
    int size = vsnprintf(nullptr, 0, format, copy);
    va_end(copy);
    if(size < 0) return;
    std::vector<char> text((size_t)size + 1);
    vsnprintf(text.data(), text.size(), format, args);
    std::vector<char> message(text.size() + 64 + (file_name ? strlen(file_name) : 0));
    snprintf(message.data(), message.size(), "%s(%-4u): %s%s\n", file_name, line_number, prefix, text.data());
    if(userMessageCallback) userMessageCallback(message.data(), kGfxVerbosity_Info);
}

void GFX_PRINTLN_IMPL(char const *file_name, uint32_t line_number, char const *format, ...)
{
    va_list args; va_start(args, format);
    Output("", file_name, line_number, format, args);
    va_end(args);
}

void GFX_PRINT_WARNING_IMPL(char const *file_name, uint32_t line_number, char const *format, ...)
{
    va_list args; va_start(args, format);
    Output("warning: ", file_name, line_number, format, args);
    va_end(args);
}

void GFX_PRINT_ERROR_IMPL(GfxResult result, char const *file_name, uint32_t line_number, char const *format, ...)
{
    (void)result;
    va_list args; va_start(args, format);
    Output("error: ", file_name, line_number, format, args);
    va_end(args);
}

GfxResult GFX_SET_ERROR_IMPL(GfxResult result, char const *file_name, uint32_t line_number, char const *format, ...)
{
    va_list args; va_start(args, format);
    Output("error: ", file_name, line_number, format, args);
    va_end(args);
    return result;
}
