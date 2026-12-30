#pragma once
#include <fontconfig/fontconfig.h>
#include <fontconfig/fcfreetype.h>
#include <glib.h>
static inline gchar *register_lyric_font(const gchar *path) {
    if (!path || !g_path_is_absolute(path) || !g_file_test(path,G_FILE_TEST_IS_REGULAR)) return NULL;
    g_autofree char *lower=g_ascii_strdown(path,-1);
    if (!g_str_has_suffix(lower,".ttf") && !g_str_has_suffix(lower,".otf")) return NULL;
    int count=0;
    FcPattern *pat=FcFreeTypeQuery((const FcChar8 *)path,0,NULL,&count);
    if(!pat)return NULL;
    FcChar8 *name=NULL;
    gchar *result=NULL;
    if(FcPatternGetString(pat,FC_FAMILY,0,&name)==FcResultMatch &&
       FcConfigAppFontAddFile(FcConfigGetCurrent(),(const FcChar8 *)path))
        result=g_strdup((const char*)name);
    FcPatternDestroy(pat);
    return result;
}
