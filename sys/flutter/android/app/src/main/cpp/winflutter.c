#include "flutter_compat.h"
#include <stdint.h>
#include "hack.h"
#include "func_tab.h"   /* for extended commands */
#include "dlb.h"
#include <stdarg.h>
#include <errno.h>
#ifdef FLUTTER_WIN32
#include <direct.h>
#include <io.h>
#else
#include <dirent.h>
#include <sys/stat.h>
#endif

#define LOG_TAG "NetHackFlutter"

#ifdef FLUTTER_ANDROID
#include <android/log.h>
#define LOGI(...) __android_log_print(ANDROID_LOG_INFO, LOG_TAG, __VA_ARGS__)
#define LOGD(...) __android_log_print(ANDROID_LOG_DEBUG, LOG_TAG, __VA_ARGS__)
#define LOGE(...) __android_log_print(ANDROID_LOG_ERROR, LOG_TAG, __VA_ARGS__)
#else
#define LOGI(...) debuglog(__VA_ARGS__)
#define LOGD(...) debuglog(__VA_ARGS__)
#define LOGE(...) debuglog(__VA_ARGS__)
#endif

typedef void (*DartLogCallback)(const char* msg);
static DartLogCallback g_dart_log_cb = NULL;
#if defined(FLUTTER_WIN32) && defined(NETHACK_JP)
extern int g_language_is_jp;
#elif defined(NETHACK_JP)
int g_language_is_jp = 1;
#else
int g_language_is_jp = 0;
#endif

NH_EXPORT void RegisterDartLogCallback(DartLogCallback cb) {
    g_dart_log_cb = cb;
}

NH_EXPORT void flutter_set_language_mode(int is_jp) {
    g_language_is_jp = is_jp ? 1 : 0;
}

#define NUM_LOG_BUFS 32
#define LOG_BUF_SIZE 2048

void debuglog(const char *fmt, ...) {
    static char log_bufs[NUM_LOG_BUFS][LOG_BUF_SIZE];
    static int log_buf_idx = 0;

    char* buf = log_bufs[log_buf_idx];
    log_buf_idx = (log_buf_idx + 1) % NUM_LOG_BUFS;

    va_list args;
    va_start(args, fmt);
    vsnprintf(buf, LOG_BUF_SIZE, fmt, args);
    va_end(args);

#ifdef FLUTTER_ANDROID
    LOGD("%s", buf);
#elif defined(FLUTTER_WIN32)
    OutputDebugStringA(buf);
    OutputDebugStringA("\n");
#endif
    if (g_dart_log_cb) {
        g_dart_log_cb(buf);
    }
}

// 前方宣言
static int flutter_nhgetch(void);
static void flutter_nhbell(void);
static void flutter_status_enablefield(int fieldidx, const char *nm, const char *fmt, boolean enable);
extern char *decode_mixed(char *, const char *); // src/windows.c の関数 (\GXXXXNNNN → showsym 1 文字)
extern boolean bind_mousebtn(int, const char *); // src/cmd.c のマウスバインディング関数

#ifdef NETHACK_JP
extern const char *jp_role_name_for_display(int role_idx, int gender);
extern const char *jp_race_noun_for_display(int race_idx);
#else
#define jp_role_name_for_display(r, g) (roles[(r)].name.m)
#define jp_race_noun_for_display(r) (races[(r)].noun)
#endif

static int palette[CLR_MAX] = {
	0xFF546E7A,	// CLR_BLACK
	0xFFFF5252,	// CLR_RED
	0xFF38D9A9,	// CLR_GREEN
	0xFFBA7C59, // CLR_BROWN
	0xFF42A5F5,	// CLR_BLUE
	0xFFBA68C8,	// CLR_MAGENTA
	0xFF26C6DA,	// CLR_CYAN
	0xFFCFD8DC,	// CLR_GRAY
	0xFFECEFF1,	// NO_COLOR
	0xFFFFA726,	// CLR_ORANGE
	0xFF69F0AE,	// CLR_BRIGHT_GREEN
	0xFFFFEE58,	// CLR_YELLOW
	0xFF80D8FF,	// CLR_BRIGHT_BLUE
	0xFFFF4081,	// CLR_BRIGHT_MAGENTA
	0xFF84FFFF,	// CLR_BRIGHT_CYAN
	0xFFFFFFFF	// CLR_WHITE
};

int nhcolor_to_RGB(int c)
{
	if(c >= 0 && c < CLR_MAX)
		return palette[c];
	return 0xFF000000;
}

// NetHack Core 参照用の補完シンボル群（sys/android 非依存化用）
struct window_procs and_procs = {
    "and",
    (enum wp_ids) 0,
    WC_COLOR | WC_HILITE_PET | WC_INVERSE | WC_EIGHT_BIT_IN | WC_PERM_INVENT,
    WC2_HILITE_STATUS | WC2_FLUSH_STATUS | WC2_SUPPRESS_HIST | WC2_STATUSLINES | WC2_EXTRASTATUS,
    {1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0},
};
/* DartHack: implement quit_possible as a proper function stub instead of an int variable */
void
quit_possible(void)
{
    return;
}

void and_get_dumplog_dir(char *buf) {
    if (buf) {
        Strcpy(buf, ".");
    }
}

/* xlogfile の1行から指定キー（例: "starttime="）の数値トークンを抽出する */
static int extract_xlog_token(const char *line, const char *key, char *out, size_t out_sz) {
    size_t klen = strlen(key);
    const char *p = line;
    while (p && *p) {
        const char *sep = strchr(p, '\t');
        size_t tok_len = sep ? (size_t)(sep - p) : strlen(p);
        if (tok_len > klen && strncmp(p, key, klen) == 0) {
            size_t vlen = tok_len - klen;
            while (vlen > 0 && (p[klen + vlen - 1] == '\r' || p[klen + vlen - 1] == '\n')) {
                vlen--;
            }
            if (vlen == 0 || vlen >= out_sz) return 0;
            memcpy(out, p + klen, vlen);
            out[vlen] = '\0';
            return 1;
        }
        if (!sep) break;
        p = sep + 1;
    }
    return 0;
}

/* xlogfile に残存するスコアと紐付かない dumplogs/dump_*.txt を削除する */
void flutter_sync_dumplogs_with_xlogfile(const char *xlog_path) {
    const char *path = (xlog_path && *xlog_path) ? xlog_path : "xlogfile";
    char **valid_names = NULL;
    size_t valid_count = 0;
    size_t valid_cap = 0;

    errno = 0;
    FILE *fp = fopen(path, "r");
    if (!fp) {
        /* 未存在(ENOENT)以外のエラー時は誤削除を防ぐためスキップ */
        if (errno != ENOENT) {
            LOGE("flutter_sync_dumplogs_with_xlogfile: fopen('%s') failed (errno=%d), skipping GC", path, errno);
            return;
        }
    } else {
        size_t line_cap = 8192;
        char *line = (char *)malloc(line_cap);
        if (!line) {
            fclose(fp);
            return;
        }
        int ch;
        size_t len = 0;
        while (1) {
            ch = fgetc(fp);
            if (ch == '\n' || ch == EOF) {
                if (len > 0) {
                    line[len] = '\0';
                    char st[64], et[64];
                    if (extract_xlog_token(line, "starttime=", st, sizeof(st)) &&
                        extract_xlog_token(line, "endtime=", et, sizeof(et))) {
                        char fname[160];
                        snprintf(fname, sizeof(fname), "dump_%s_%s.txt", st, et);
                        if (valid_count >= valid_cap) {
                            size_t new_cap = valid_cap ? valid_cap * 2 : 128;
                            char **tmp = (char **)realloc(valid_names, new_cap * sizeof(char *));
                            if (tmp) {
                                valid_names = tmp;
                                valid_cap = new_cap;
                            }
                        }
                        if (valid_count < valid_cap) {
                            char *dup = (char *)malloc(strlen(fname) + 1);
                            if (dup) {
                                strcpy(dup, fname);
                                valid_names[valid_count++] = dup;
                            }
                        }
                    }
                    len = 0;
                }
                if (ch == EOF) break;
            } else if (ch != '\r') {
                if (len + 1 >= line_cap && line_cap < 65536) {
                    size_t new_cap = line_cap * 2;
                    char *new_line = (char *)realloc(line, new_cap);
                    if (new_line) {
                        line = new_line;
                        line_cap = new_cap;
                    }
                }
                if (len + 1 < line_cap) {
                    line[len++] = (char)ch;
                }
            }
        }
        free(line);
        fclose(fp);
    }

#ifdef FLUTTER_WIN32
    struct _finddata_t fd;
    intptr_t h = _findfirst("dumplogs\\dump_*.txt", &fd);
    if (h != -1) {
        do {
            if (fd.attrib & _A_SUBDIR) continue;
            int keep = 0;
            for (size_t i = 0; i < valid_count; i++) {
                if (strcmp(fd.name, valid_names[i]) == 0) {
                    keep = 1;
                    break;
                }
            }
            if (!keep) {
                char full[512];
                snprintf(full, sizeof(full), "dumplogs\\%s", fd.name);
                remove(full);
            }
        } while (_findnext(h, &fd) == 0);
        _findclose(h);
    }
#else
    DIR *dir = opendir("dumplogs");
    if (dir) {
        struct dirent *ent;
        while ((ent = readdir(dir)) != NULL) {
            const char *name = ent->d_name;
            size_t nlen = strlen(name);
            if (nlen <= 9 || strncmp(name, "dump_", 5) != 0 ||
                strcmp(name + nlen - 4, ".txt") != 0) {
                continue;
            }
            int keep = 0;
            for (size_t i = 0; i < valid_count; i++) {
                if (strcmp(name, valid_names[i]) == 0) {
                    keep = 1;
                    break;
                }
            }
            if (!keep) {
                char full[512];
                snprintf(full, sizeof(full), "dumplogs/%s", name);
                remove(full);
            }
        }
        closedir(dir);
    }
#endif

    for (size_t i = 0; i < valid_count; i++) {
        free(valid_names[i]);
    }
    free(valid_names);
}

void and_you_die(void) {
}

void lock_mouse_cursor(boolean lock UNUSED) {
}

void load_usersound(const char *filename UNUSED) {
}

/* サウンドカテゴリ (Flutter / Dart 共通定義) */
enum sound_category {
    SOUND_CAT_SE = 1,
    SOUND_CAT_HEROMUSIC = 2,
    SOUND_CAT_ACHIEVEMENT = 3,
    SOUND_CAT_BGM = 4,
    SOUND_CAT_VOICE = 5,
    SOUND_CAT_AMBIENCE = 6,
};

typedef void (*DartSoundEventCallback)(
    int category,
    const char *filename,
    const char *text,
    int volume,
    int loopOrFlag
);
static DartSoundEventCallback g_sound_event_cb = NULL;

/* FFI 用非同期 Use-After-Free 防止リングバッファ (最低256面) */
#define SOUND_BUF_COUNT 256
#define SOUND_BUF_LEN 512
static char g_sound_buf[SOUND_BUF_COUNT][SOUND_BUF_LEN];
static volatile int g_sound_buf_idx = 0;

static const char* sound_buffer_copy(const char *str) {
    if (!str) return "";
    int idx = __sync_fetch_and_add(&g_sound_buf_idx, 1) & (SOUND_BUF_COUNT - 1);
    char *buf = g_sound_buf[idx];
    strncpy(buf, str, SOUND_BUF_LEN - 1);
    buf[SOUND_BUF_LEN - 1] = '\0';
    return buf;
}

extern char *get_sound_effect_filename(int32_t seidint, char *buf, size_t bufsz, int32_t approach);

static void androidsound_init_nhsound(void) {
    debuglog("androidsound_init_nhsound called");
}

static void androidsound_exit_nhsound(const char *reason) {
    debuglog("androidsound_exit_nhsound: %s", reason ? reason : "");
}

static void androidsound_soundeffect(char *desc UNUSED, int32_t seid, int32_t volume) {
    if (!g_sound_event_cb) return;
    char ogg_name[128];
    char base_buf[128];
    char *base = get_sound_effect_filename(seid, base_buf, sizeof(base_buf), sff_base_only);
    if (base && *base) {
        snprintf(ogg_name, sizeof(ogg_name), "%s.ogg", base);
    } else {
        snprintf(ogg_name, sizeof(ogg_name), "se_%d.ogg", (int)seid);
    }
    const char *safe_filename = sound_buffer_copy(ogg_name);
    g_sound_event_cb(SOUND_CAT_SE, safe_filename, "", volume, 0);
}

static void androidsound_hero_playnotes(int32_t instrument, const char *str, int32_t volume) {
    if (!g_sound_event_cb || !str) return;
    char resourcename[128] = {0};
    int is_single_file = 0;

    switch(instrument) {
        case ins_flute:
            strcpy(resourcename, "sound_Wooden_Flute");
            break;
        case ins_pan_flute:
            strcpy(resourcename, "sound_Magic_Flute");
            break;
        case ins_english_horn:
            strcpy(resourcename, "sound_Tooled_Horn");
            break;
        case ins_french_horn:
            strcpy(resourcename, "sound_Frost_Horn.ogg");
            is_single_file = 1;
            break;
        case ins_baritone_sax:
            strcpy(resourcename, "sound_Fire_Horn.ogg");
            is_single_file = 1;
            break;
        case ins_trumpet:
            strcpy(resourcename, "sound_Bugle");
            break;
        case ins_orchestral_harp:
            strcpy(resourcename, "sound_Wooden_Harp");
            break;
        case ins_cello:
            strcpy(resourcename, "sound_Magic_Harp");
            break;
        case ins_tinkle_bell:
            strcpy(resourcename, "sound_Bell.ogg");
            is_single_file = 1;
            break;
        case ins_taiko_drum:
            strcpy(resourcename, "sound_Drum_Of_Earthquake.ogg");
            is_single_file = 1;
            break;
        case ins_melodic_tom:
            strcpy(resourcename, "sound_Leather_Drum.ogg");
            is_single_file = 1;
            break;
        default:
            strcpy(resourcename, "sound_Wooden_Flute");
            break;
    }

    const char *safe_filename = sound_buffer_copy(resourcename);
    const char *safe_notes = sound_buffer_copy(is_single_file ? "" : str);
    g_sound_event_cb(SOUND_CAT_HEROMUSIC, safe_filename, safe_notes, volume, is_single_file);
}

static void androidsound_sound_achievement(schar arg1, schar arg2, int32_t avals UNUSED) {
    if (!g_sound_event_cb) return;
    char fname[64] = {0};
    if (arg2 == sa2_splashscreen) {
        strcpy(fname, "sa2_splashscreen.ogg");
    } else if (arg2 == sa2_newgame_nosplash) {
        strcpy(fname, "sa2_newgame_nosplash.ogg");
    } else if (arg2 == sa2_xplevelup) {
        strcpy(fname, "sa2_xplevelup.ogg");
        if (program_state.in_moveloop && !program_state.gameover && isok(u.ux, u.uy)) {
            flutter_anim_vfx(7 /* LEVEL_UP */, (int) u.ux, (int) u.uy,
                             (int) u.ux, (int) u.uy, 0, 1);
            flutter_anim_float_text(6 /* LEVEL_UP */, (int) u.ux, (int) u.uy,
                                    (int) u.ulevel, 0);
        }
    } else if (arg2 == sa2_xpleveldown) {
        strcpy(fname, "sa2_xpleveldown.ogg");
    } else if (arg1 > 0) {
        static const char *const ach_names[] = {
            "", "ach_bell.ogg", "ach_hell.ogg", "ach_cndl.ogg", "ach_book.ogg",
            "ach_invk.ogg", "ach_amul.ogg", "ach_endg.ogg", "ach_astr.ogg",
            "ach_uwin.ogg", "ach_mine_prize.ogg", "ach_soko_prize.ogg", "ach_medu.ogg",
            "ach_blnd.ogg", "ach_nude.ogg", "ach_mine.ogg", "ach_town.ogg",
            "ach_shop.ogg", "ach_tmpl.ogg", "ach_orcl.ogg", "ach_novl.ogg",
            "ach_soko.ogg", "ach_bgrm.ogg"
        };
        if (arg1 >= 1 && arg1 < (schar)(sizeof(ach_names)/sizeof(ach_names[0])) && ach_names[arg1][0]) {
            strcpy(fname, ach_names[arg1]);
        } else if (arg1 == 31) {
            strcpy(fname, "ach_tune.ogg");
        } else {
            snprintf(fname, sizeof(fname), "ach_%d.ogg", (int)arg1);
        }
    } else {
        strcpy(fname, "sa2_generic.ogg");
    }

    const char *safe_filename = sound_buffer_copy(fname);
    g_sound_event_cb(SOUND_CAT_ACHIEVEMENT, safe_filename, "", 100, 0);
}

static void androidsound_verbal(char *text, int32_t gender UNUSED, int32_t tone UNUSED, int32_t vol, int32_t moreinfo) {
    if (!g_sound_event_cb) return;
    const char *fname = "voice_mon_generic.ogg";
    if (moreinfo == voice_deity) {
        fname = "voice_deity.ogg";
    } else if (moreinfo == voice_oracle) {
        fname = "voice_oracle.ogg";
    } else if (moreinfo == voice_talking_artifact) {
        fname = "voice_talking_artifact.ogg";
    } else if (moreinfo == voice_throne) {
        fname = "voice_throne.ogg";
    } else if (moreinfo == voice_death) {
        fname = "voice_death.ogg";
    }

    const char *safe_filename = sound_buffer_copy(fname);
    const char *safe_text = sound_buffer_copy(text ? text : "");
    g_sound_event_cb(SOUND_CAT_VOICE, safe_filename, safe_text, vol, moreinfo);
}

static void androidsound_ambience(int32_t ambience_action, int32_t ambienceid, int32_t proximity) {
    if (!g_sound_event_cb) return;

    const char *fname = "";
    int category = SOUND_CAT_BGM;

    switch (ambienceid) {
    /* フロア・ダンジョンBGM (SOUND_CAT_BGM) */
    case amb_dungeon: fname = "amb_dungeon.ogg"; break;
    case amb_mines: fname = "amb_mines.ogg"; break;
    case amb_sokoban: fname = "amb_sokoban.ogg"; break;
    case amb_town: fname = "amb_town.ogg"; break;
    case amb_quest: fname = "amb_quest.ogg"; break;
    case amb_gehennom: fname = "amb_gehennom.ogg"; break;
    case amb_vlad: fname = "amb_vlad.ogg"; break;
    case amb_wizard_tower: fname = "amb_wizard_tower.ogg"; break;
    case amb_astral: fname = "amb_astral.ogg"; break;
    case amb_ludios: fname = "amb_ludios.ogg"; break;
    case amb_tutorial: fname = "amb_tutorial.ogg"; break;
    case amb_oracle: fname = "amb_oracle.ogg"; break;
    case amb_rogue: fname = "amb_rogue.ogg"; break;
    case amb_bigroom: fname = "amb_bigroom.ogg"; break;
    case amb_medusa: fname = "amb_medusa.ogg"; break;
    case amb_castle: fname = "amb_castle.ogg"; break;
    case amb_minend: fname = "amb_minend.ogg"; break;
    case amb_sokoend: fname = "amb_sokoend.ogg"; break;
    case amb_quest_nemesis: fname = "amb_quest_nemesis.ogg"; break;
    case amb_valley: fname = "amb_valley.ogg"; break;
    case amb_juiblex: fname = "amb_juiblex.ogg"; break;
    case amb_baalzebub: fname = "amb_baalzebub.ogg"; break;
    case amb_asmodeus: fname = "amb_asmodeus.ogg"; break;
    case amb_orcus: fname = "amb_orcus.ogg"; break;
    case amb_fakewiz: fname = "amb_fakewiz.ogg"; break;
    case amb_sanctum: fname = "amb_sanctum.ogg"; break;
    case amb_plane_earth: fname = "amb_plane_earth.ogg"; break;
    case amb_plane_air: fname = "amb_plane_air.ogg"; break;
    case amb_plane_fire: fname = "amb_plane_fire.ogg"; break;
    case amb_plane_water: fname = "amb_plane_water.ogg"; break;
    case amb_ascension: fname = "amb_ascension.ogg"; break;
    case amb_title: fname = "amb_title.ogg"; break;
    case amb_gameover: fname = "amb_gameover.ogg"; break;

    /* 地形・天候環境音 (SOUND_CAT_AMBIENCE) */
    case amb_water: fname = "amb_water.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_lava: fname = "amb_lava.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_wind: fname = "amb_wind.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_rain: fname = "amb_rain.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_swamp: fname = "amb_swamp.ogg"; category = SOUND_CAT_AMBIENCE; break;

    /* 部屋・施設環境音・ルームBGM (SOUND_CAT_AMBIENCE) */
    case amb_in_a_shop: fname = "amb_in_a_shop.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_inside_temple: fname = "amb_inside_temple.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_inside_vault: fname = "amb_inside_vault.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_inside_leprehall: fname = "amb_inside_leprehall.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_approaching_oracle: fname = "amb_approaching_oracle.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_in_a_court: fname = "amb_in_a_court.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_in_a_barracks: fname = "amb_in_a_barracks.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_in_a_zoo: fname = "amb_in_a_zoo.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_in_a_beehive: fname = "amb_in_a_beehive.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_inside_anthole: fname = "amb_inside_anthole.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_in_cemetery: fname = "amb_in_cemetery.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_in_a_cockatrice_nest: fname = "amb_in_a_cockatrice_nest.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_in_a_lemure_pit: fname = "amb_in_a_lemure_pit.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_in_a_migot_nest: fname = "amb_in_a_migot_nest.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_in_a_black_market: fname = "amb_in_a_black_market.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_inside_morgue: fname = "amb_inside_morgue.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_inside_armory: fname = "amb_inside_armory.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_inside_pool: fname = "amb_inside_pool.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_inside_garden: fname = "amb_inside_garden.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_inside_library: fname = "amb_inside_library.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_inside_nymph_garden: fname = "amb_inside_nymph_garden.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_theme_boulder_room: fname = "amb_theme_boulder_room.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_theme_trap_room: fname = "amb_theme_trap_room.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_theme_buried_treasure: fname = "amb_theme_buried_treasure.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_theme_buried_zombies: fname = "amb_theme_buried_zombies.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_theme_massacre: fname = "amb_theme_massacre.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_theme_statuary: fname = "amb_theme_statuary.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_theme_light_source: fname = "amb_theme_light_source.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_theme_temple_of_the_gods: fname = "amb_theme_temple_of_the_gods.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_theme_ghost_adventurer: fname = "amb_theme_ghost_adventurer.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_theme_storeroom: fname = "amb_theme_storeroom.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_theme_teleport_hub: fname = "amb_theme_teleport_hub.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_theme_mausoleum: fname = "amb_theme_mausoleum.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_theme_pillars: fname = "amb_theme_pillars.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_theme_fake_delphi: fname = "amb_theme_fake_delphi.ogg"; category = SOUND_CAT_AMBIENCE; break;
    /* DartHack: 不足していた特別部屋・テーマ部屋BGMマッピングを追加 */
    case amb_in_swamp_room: fname = "amb_in_swamp_room.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_in_a_morgue: fname = "amb_in_a_morgue.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_theme_nymph_garden: fname = "amb_theme_nymph_garden.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_theme_spider_nest: fname = "amb_theme_spider_nest.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_theme_ice_room: fname = "amb_theme_ice_room.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_theme_cloud_room: fname = "amb_theme_cloud_room.ogg"; category = SOUND_CAT_AMBIENCE; break;
    case amb_theme_meat_room: fname = "amb_theme_meat_room.ogg"; category = SOUND_CAT_AMBIENCE; break;

    default:
        fname = "";
        break;
    }

    if (!*fname) return;

    const char *safe_filename = sound_buffer_copy(fname);
    g_sound_event_cb(category, safe_filename, "", proximity, ambience_action);
}

static void androidsound_play_usersound(char *filename, int32_t volume, int32_t idx UNUSED) {
    if (!g_sound_event_cb || !filename) return;
    const char *safe_filename = sound_buffer_copy(filename);
    g_sound_event_cb(SOUND_CAT_SE, safe_filename, "", volume, 0);
}

struct sound_procs androidsound_procs = {
    "androidsound",
    soundlib_androidsound,
    SOUND_TRIGGER_USERSOUNDS | SOUND_TRIGGER_HEROMUSIC
        | SOUND_TRIGGER_ACHIEVEMENTS | SOUND_TRIGGER_SOUNDEFFECTS
        | SOUND_TRIGGER_AMBIENCE | SOUND_TRIGGER_VERBAL,
    androidsound_init_nhsound,
    androidsound_exit_nhsound,
    androidsound_sound_achievement,
    androidsound_soundeffect,
    androidsound_hero_playnotes,
    androidsound_play_usersound,
    androidsound_ambience,
    androidsound_verbal,
};

static struct window_procs flutter_procs = {
    "flutter",
    (enum wp_ids) 0,
    WC_COLOR | WC_HILITE_PET | WC_INVERSE | WC_EIGHT_BIT_IN,
    WC2_HILITE_STATUS | WC2_FLUSH_STATUS | WC2_SUPPRESS_HIST | WC2_U_UTF8STR | WC2_EXTRACOLORS | WC2_STATUSLINES | WC2_EXTRASTATUS,
    {1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0},
};

struct window_procs tty_procs;

static winid flutter_create_nhwindow(int type);
static void flutter_start_menu(winid wid, unsigned long behavior);
static void flutter_add_menu(winid wid, const glyph_info *glyphinfo, const anything *ident, char accelerator, char groupacc, int attr, int color, const char *str, unsigned int itemflags);
static void flutter_end_menu(winid wid, const char *prompt);
static int flutter_select_menu(winid wid, int how, menu_item **selected);
static int flutter_get_ext_cmd(void);
static int flutter_do_ext_cmd_menu(boolean complete);
static void flutter_destroy_nhwindow(winid window);
static void flutter_display_file(const char *name, boolean complain);
static void flutter_putstr(winid window, int attr, const char* str);
void flutter_putmixed_with_tile(winid window, int attr, int tile, const char* str);
static void flutter_status_update(int idx, genericptr_t ptr, int chg, int percent, int color, unsigned long *colormasks);
static void flutter_exit_nhwindows(const char* str);
static void reset_autosave_state(void);
static int flutter_doprev_message(void);
static void flutter_number_pad(int state);
static void flutter_delay_output(void);
static char* flutter_getmsghistory(boolean init);
static void flutter_putmsghistory(const char *msg, boolean restoring);
static void flutter_save_message(const char* msg);
extern void genl_status_update(int idx, genericptr_t ptr, int chg, int percent, int color, unsigned long *colormasks);
extern glyph_map glyphmap[MAX_GLYPH];

static const unsigned short cp437_to_unicode[256] = {
    0x00A0, 0x263A, 0x263B, 0x2665, 0x2666, 0x2663, 0x2660, 0x2022, 0x25D8, 0x25CB, 0x25D9, 0x2660, 0x2661, 0x266A, 0x266B, 0x2609,
    0x25BA, 0x25C4, 0x2195, 0x203C, 0x00B6, 0x00A7, 0x25AC, 0x2607, 0x2191, 0x2193, 0x2192, 0x2190, 0x221F, 0x2194, 0x25B2, 0x25BC,
    0x0020, 0x0021, 0x0022, 0x0023, 0x0024, 0x0025, 0x0026, 0x0027, 0x0028, 0x0029, 0x002A, 0x002B, 0x002C, 0x002D, 0x002E, 0x002F,
    0x0030, 0x0031, 0x0032, 0x0033, 0x0034, 0x0035, 0x0036, 0x0037, 0x0038, 0x0039, 0x003A, 0x003B, 0x003C, 0x003D, 0x003E, 0x003F,
    0x0040, 0x0041, 0x0042, 0x0043, 0x0044, 0x0045, 0x0046, 0x0047, 0x0048, 0x0049, 0x004A, 0x004B, 0x004C, 0x004D, 0x004E, 0x004F,
    0x0050, 0x0051, 0x0052, 0x0053, 0x0054, 0x0055, 0x0056, 0x0057, 0x0058, 0x0059, 0x005A, 0x005B, 0x005C, 0x005D, 0x005E, 0x005F,
    0x0060, 0x0061, 0x0062, 0x0063, 0x0064, 0x0065, 0x0066, 0x0067, 0x0068, 0x0069, 0x006A, 0x006B, 0x006C, 0x006D, 0x006E, 0x006F,
    0x0070, 0x0071, 0x0072, 0x0073, 0x0074, 0x0075, 0x0076, 0x0077, 0x0078, 0x0079, 0x007A, 0x007B, 0x007C, 0x007D, 0x007E, 0x2206,
    0x00C7, 0x00FC, 0x00E9, 0x00E2, 0x00E4, 0x00E0, 0x00E5, 0x00E7, 0x00EA, 0x00EB, 0x00E8, 0x00EF, 0x00EE, 0x00EC, 0x00C4, 0x00C5,
    0x00C9, 0x00E6, 0x00C6, 0x00F4, 0x00F6, 0x00F2, 0x00FB, 0x00F9, 0x00FF, 0x00D6, 0x00DC, 0x00A2, 0x00A3, 0x00A5, 0x20A3, 0x0192,
    0x00E1, 0x00ED, 0x00F3, 0x00FA, 0x00F1, 0x00D1, 0x00AA, 0x00BA, 0x00BF, 0x2310, 0x00AC, 0x00BD, 0x00BC, 0x00A1, 0x00AB, 0x00BB,
    0x2591, 0x2592, 0x2591, 0x2502, 0x2524, 0x2561, 0x2562, 0x2556, 0x2555, 0x2563, 0x2551, 0x2557, 0x255D, 0x255C, 0x255B, 0x2510,
    0x2514, 0x2534, 0x252C, 0x251C, 0x2500, 0x253C, 0x255E, 0x255F, 0x255A, 0x2554, 0x2569, 0x2566, 0x2560, 0x2550, 0x256C, 0x2567,
    0x2568, 0x2564, 0x2565, 0x2559, 0x2558, 0x2552, 0x2553, 0x256B, 0x256A, 0x2518, 0x250C, 0x2588, 0x2584, 0x258C, 0x2590, 0x2580,
    0x03B1, 0x00DF, 0x0393, 0x03C0, 0x03A3, 0x03C3, 0x00B5, 0x03C4, 0x03A6, 0x0398, 0x03A9, 0x03B4, 0x221E, 0x03C6, 0x25A0, 0x002B,
    0x2261, 0x00B1, 0x2265, 0x2264, 0x2320, 0x2321, 0x00F7, 0x2248, 0x00B0, 0x2219, 0x00B7, 0x221A, 0x207F, 0x00B2, 0x25A0, 0x00A0
};

// Dart側への中継用コールバック関数の型定義
typedef void (*DartCreateWindowCallback)(int winId, int type);
typedef void (*DartClearWindowCallback)(int winId);
typedef void (*DartDisplayWindowCallback)(int winId, int blocking, int isPlain);
typedef void (*DartDestroyWindowCallback)(int winId);
typedef void (*DartCursCallback)(int winId, int x, int y);
typedef void (*DartPutStrCallback)(int winId, int attr, const char* str);
typedef void (*DartPrintGlyphCallback)(int winId, int x, int y, int tile, int ch, int color, int special, int bktile, int bkchar, int bkcolor);
typedef void (*DartNotifyInputCallback)(int requestId, int inputState);
typedef void (*DartStartMenuCallback)(int winId);
typedef void (*DartAddMenuCallback)(int winId, intptr_t ident, int accelerator, int groupacc, int attr, const char* str, int preselected, int color, int tile);
typedef void (*DartEndMenuCallback)(int winId, const char* prompt);
typedef void (*DartSelectMenuCallback)(int winId, int how);
typedef void (*DartYnFunctionCallback)(const char* question, const char* choices, int def);
typedef void (*DartGetLineCallback)(const char* prompt, const char* initText);
typedef void (*DartAskNameCallback)(const char* saves, int maxChars);
typedef void (*DartExitCallback)(const char* msg);
typedef void (*DartNumberPadModeCallback)(int state);
typedef void (*DartCliparoundCallback)(int x, int y, int playerX, int playerY);
typedef void (*DartPutMixedWithTileCallback)(int winId, int attr, int tile, const char* str);
typedef void (*DartNewLevelRestCallback)(void);
typedef void (*DartPermInventEventCallback)(int eventType, const char* payload);
typedef void (*DartAnimEventCallback)(int32_t turnId, int32_t eventType, int32_t entityId, int32_t fromX, int32_t fromY, int32_t toX, int32_t toY, int32_t param1, int32_t param2, int32_t param3);

static DartNewLevelRestCallback g_new_level_rest_cb = NULL;
static DartPermInventEventCallback g_perm_invent_cb = NULL;
static DartAnimEventCallback g_anim_event_cb = NULL;

/* アニメーション設定・世代・座標追跡 */
static volatile int g_anim_enabled = 1;
static volatile int g_anim_speed_mode = 1; /* 0:fast, 1:normal, 2:slow */
static volatile int g_floating_text_enabled = 1;
static volatile int g_anim_turn_id = 0;
static volatile int g_projectile_anim_active = 0;
static int g_proj_has_seed = 0;
static int g_proj_seed_x = -1;
static int g_proj_seed_y = -1;
static int g_last_hero_x = -1;
static int g_last_hero_y = -1;

/* 全状態変化・持続マイクロ演出トラッカー（Cコア改変ゼロ・ロード時誤発火防止付き） */
static int g_status_baseline_ready = 0;
static uint32_t g_prev_hero_status_mask = 0;
static int g_prev_hero_hunger = NOT_HUNGRY;
static int g_prev_hero_cap = UNENCUMBERED;
static uint16_t g_prev_ambient_status[COLNO][ROWNO];

#define FLUTTER_MAX_TRACKED_MONS 512
typedef struct {
    unsigned int m_id;
    uint16_t mask;
    uint32_t seen_gen;
} MonStatusTrackEntry;
static MonStatusTrackEntry g_mon_status_tracks[FLUTTER_MAX_TRACKED_MONS];
static int g_mon_status_track_count = 0;
static uint32_t g_mon_status_gen = 0;

static void reset_status_trackers(int send_clear_event);
static void sync_statuses_at_turn_boundary(void);

NH_EXPORT void SetFloatingTextEnabledFlutter(int32_t enabled) {
    g_floating_text_enabled = enabled ? 1 : 0;
    debuglog("SetFloatingTextEnabledFlutter: enabled=%d", g_floating_text_enabled);
}

/* 常時表示インベントリ (perm_invent) 専用スナップショットバッファ (4面×16KB) */
#define PERMINV_EVT_CLEAR 0
#define PERMINV_EVT_SNAPSHOT 1
#define PERMINV_EVT_ENTER_SCROLL 2
#define PERMINV_SNAP_COUNT 4
#define PERMINV_SNAP_SIZE 16384
static char g_perminv_snaps[PERMINV_SNAP_COUNT][PERMINV_SNAP_SIZE];
static int g_perminv_snap_idx = 0;
static char g_perminv_work[PERMINV_SNAP_SIZE];
static size_t g_perminv_work_len = 0;
static int g_perminv_initial_synced = 0;
static volatile int g_pending_perm_invent_update = 0;
static volatile int g_pending_perm_invent_val = 0;
static volatile int g_pending_item_action_let = 0;

static DartCreateWindowCallback g_create_window_cb = NULL;
static DartClearWindowCallback g_clear_window_cb = NULL;
static DartDisplayWindowCallback g_display_window_cb = NULL;
static DartDestroyWindowCallback g_destroy_window_cb = NULL;
static DartCursCallback g_curs_cb = NULL;
static DartPutStrCallback g_putstr_cb = NULL;
static DartPrintGlyphCallback g_print_glyph_cb = NULL;
static DartNotifyInputCallback g_dart_notify_input_cb = NULL;
static DartStartMenuCallback g_start_menu_cb = NULL;
static DartAddMenuCallback g_add_menu_cb = NULL;
static DartEndMenuCallback g_end_menu_cb = NULL;
static DartSelectMenuCallback g_select_menu_cb = NULL;
static DartYnFunctionCallback g_yn_function_cb = NULL;
static DartGetLineCallback g_getline_cb = NULL;
static DartAskNameCallback g_askname_cb = NULL;
static DartExitCallback g_exit_cb = NULL;
static DartNumberPadModeCallback g_number_pad_mode_cb = NULL;
static DartCliparoundCallback g_cliparound_cb = NULL;
static DartPutMixedWithTileCallback g_putmixed_cb = NULL;
// プレーンテキストダイアログの種別: 0: なし, 1: 一般(メッセージ履歴等), 2: クエスト文章, 3: データベース
static int g_is_plain_text_dialog = 0;

void set_flutter_plain_text_dialog(int enable) {
    g_is_plain_text_dialog = enable;
    debuglog("set_flutter_plain_text_dialog: %d", enable);
}

// 同期待信用変数
static volatile char g_yn_result = 0;
static volatile int g_yn_done = 0;
static char g_getline_result[512] = {0};
static volatile int g_getline_done = 0;
static char g_askname_result[256] = {0};
static volatile int g_askname_done = 0;
static int g_askname_mode = 0;

NH_EXPORT void SendAskNameResultToC(const char* result, int mode) {
    g_askname_mode = mode;
    if (result) {
        strncpy(g_askname_result, result, sizeof(g_askname_result) - 1);
        g_askname_result[sizeof(g_askname_result) - 1] = '\0';
    } else {
        g_askname_result[0] = '\0';
    }
    g_askname_done = 1;
    debuglog("C core received AskName result: %s (mode: %d)", g_askname_result, mode);
}

// 双方向通信用変数
static volatile int g_input_request_id = 0;
static volatile int g_last_received_key = 0;
static volatile int g_key_available = 0;
static volatile intptr_t g_selected_menu_item = -2; // -2: 未選択, -1: キャンセル
static volatile int g_exit_notified = 0;

#define FLUTTER_MAX_SELECTED_MENU 512
#define FLUTTER_MAX_POSCMD 32

// PosCmd (座標クリック) キュー
typedef struct {
    int x;
    int y;
    int mod;
} PosCmdEntry;

static PosCmdEntry g_poscmd_queue[FLUTTER_MAX_POSCMD];
static volatile int g_poscmd_head = 0;
static volatile int g_poscmd_tail = 0;
static volatile int g_poscmd_count = 0;

#define FLUTTER_MAX_KEYS 64
static int g_key_queue[FLUTTER_MAX_KEYS];
static volatile int g_key_head = 0;
static volatile int g_key_tail = 0;
static volatile int g_key_count = 0;
static volatile int g_pending_extcmd_mode = 0;
static volatile int g_in_display_blocking = 0;
static volatile int g_in_input_prompt = 0;

// flutter_nhgetch 内で PosCmd を消費した時に、その情報を
// flutter_nh_poskey に橋渡しするためのグローバル変数。
// (nhgetch からは x,y,mod ポインタを返せないため、nh_poskey が
//  次の readchar サイクルでクリックイベントとして配送する。)
static volatile int g_pending_poscmd_x = 0;
static volatile int g_pending_poscmd_y = 0;
static volatile int g_pending_poscmd_mod = 1;
static volatile int g_pending_poscmd = 0;
static volatile int g_selected_menu_count = -2; // -2: 待機, -1: キャンセル, 0以上: 件数
static intptr_t g_selected_menu_items[FLUTTER_MAX_SELECTED_MENU] = {0};
static long g_selected_menu_counts[FLUTTER_MAX_SELECTED_MENU] = {0};

#define FLUTTER_MSG_HISTORY_MAX 64
static char* g_msg_history[FLUTTER_MSG_HISTORY_MAX] = {0};
static int g_msg_history_idx = 0;
static int g_msg_history_count = 0;
static int g_msg_history_iter = 0;

#define NUM_CONV_BUFS 256
#define CONV_BUF_SIZE 4096

// CP437混在文字列を完全に正しいUTF-8に変換するヘルパー関数 (静的リングバッファで非同期セーフ化)
static char* convert_cp437_to_utf8(const char* str) {
    if (!str) return NULL;

    static char bufs[NUM_CONV_BUFS][CONV_BUF_SIZE];
    static int buf_idx = 0;

    char* dst_buf = bufs[buf_idx];
    buf_idx = (buf_idx + 1) % NUM_CONV_BUFS;

    int len = strlen(str);
    if (len * 3 >= CONV_BUF_SIZE) {
        return (char*)str; // バッファサイズ超過時はフォールバック
    }

    const unsigned char *p = (const unsigned char *)str;
    const unsigned char *end = p + len;
    unsigned char *dst = (unsigned char*)dst_buf;

    while (p < end) {
        unsigned char c = *p;
        int char_len = 0;
        if (c < 0x80) {
            char_len = 1;
        } else if ((c & 0xE0) == 0xC0) {
            char_len = 2;
        } else if ((c & 0xF0) == 0xE0) {
            char_len = 3;
        } else if ((c & 0xF8) == 0xF0) {
            char_len = 4;
        }

        if (char_len > 1 && p + char_len > end) {
            // 文字列の末尾で不完全に切り捨てられた UTF-8 マルチバイト文字の断片。
            // 文字化けを防ぐために無視する。
            break;
        }

        if (char_len > 0 && p + char_len <= end) {
            int valid = 1;
            for (int i = 1; i < char_len; i++) {
                if ((p[i] & 0xC0) != 0x80) {
                    valid = 0;
                    break;
                }
            }
            if (valid) {
                memcpy(dst, p, char_len);
                dst += char_len;
                p += char_len;
                continue;
            }
            if (char_len > 1) {
                p++;
                continue;
            }
        }

        unsigned short unicode_val = cp437_to_unicode[c];
        int encoded_len = 0;
        unsigned char utf8_bytes[4];
        if (unicode_val < 0x80) {
            utf8_bytes[0] = (unsigned char)unicode_val;
            encoded_len = 1;
        } else if (unicode_val < 0x800) {
            utf8_bytes[0] = (unsigned char)(0xC0 | ((unicode_val >> 6) & 0x1F));
            utf8_bytes[1] = (unsigned char)(0x80 | (unicode_val & 0x3F));
            encoded_len = 2;
        } else {
            utf8_bytes[0] = (unsigned char)(0xE0 | ((unicode_val >> 12) & 0x0F));
            utf8_bytes[1] = (unsigned char)(0x80 | ((unicode_val >> 6) & 0x3F));
            utf8_bytes[2] = (unsigned char)(0x80 | (unicode_val & 0x3F));
            encoded_len = 3;
        }
        memcpy(dst, utf8_bytes, encoded_len);
        dst += encoded_len;
        p++;
    }

    *dst = '\0';
    return dst_buf;
}

typedef struct {
    DartCreateWindowCallback create_cb;
    DartClearWindowCallback clear_cb;
    DartDisplayWindowCallback display_cb;
    DartDestroyWindowCallback destroy_cb;
    DartCursCallback curs_cb;
    DartPutStrCallback putstr_cb;
    DartPrintGlyphCallback glyph_cb;
    DartNotifyInputCallback input_cb;
    DartStartMenuCallback start_menu_cb;
    DartAddMenuCallback add_menu_cb;
    DartEndMenuCallback end_menu_cb;
    DartSelectMenuCallback select_menu_cb;
    DartYnFunctionCallback yn_cb;
    DartGetLineCallback getline_cb;
    DartAskNameCallback askname_cb;
    DartExitCallback exit_cb;
    DartNumberPadModeCallback number_pad_cb;
    DartCliparoundCallback cliparound_cb;
    DartPutMixedWithTileCallback putmixed_cb;
    DartNewLevelRestCallback newlevel_rest_cb;
    DartSoundEventCallback sound_event_cb;
    DartPermInventEventCallback perm_invent_cb;
    DartAnimEventCallback anim_event_cb;
} FlutterCallbacksStruct;

NH_EXPORT void RegisterFlutterCallbacksStruct(const FlutterCallbacksStruct *cbs) {
    if (!cbs) return;
    g_create_window_cb = cbs->create_cb;
    g_clear_window_cb = cbs->clear_cb;
    g_display_window_cb = cbs->display_cb;
    g_destroy_window_cb = cbs->destroy_cb;
    g_curs_cb = cbs->curs_cb;
    g_putstr_cb = cbs->putstr_cb;
    g_print_glyph_cb = cbs->glyph_cb;
    g_dart_notify_input_cb = cbs->input_cb;
    g_start_menu_cb = cbs->start_menu_cb;
    g_add_menu_cb = cbs->add_menu_cb;
    g_end_menu_cb = cbs->end_menu_cb;
    g_select_menu_cb = cbs->select_menu_cb;
    g_yn_function_cb = cbs->yn_cb;
    g_getline_cb = cbs->getline_cb;
    g_askname_cb = cbs->askname_cb;
    g_exit_cb = cbs->exit_cb;
    g_number_pad_mode_cb = cbs->number_pad_cb;
    g_cliparound_cb = cbs->cliparound_cb;
    g_putmixed_cb = cbs->putmixed_cb;
    g_new_level_rest_cb = cbs->newlevel_rest_cb;
    g_sound_event_cb = cbs->sound_event_cb;
    g_perm_invent_cb = cbs->perm_invent_cb;
    g_anim_event_cb = cbs->anim_event_cb;
    LOGD("All Flutter callbacks registered successfully via struct!");
}

// 後方互換用
NH_EXPORT void RegisterFlutterCallbacks(
    DartCreateWindowCallback create_cb,
    DartClearWindowCallback clear_cb,
    DartDisplayWindowCallback display_cb,
    DartDestroyWindowCallback destroy_cb,
    DartCursCallback curs_cb,
    DartPutStrCallback putstr_cb,
    DartPrintGlyphCallback glyph_cb,
    DartNotifyInputCallback input_cb,
    DartStartMenuCallback start_menu_cb,
    DartAddMenuCallback add_menu_cb,
    DartEndMenuCallback end_menu_cb,
    DartSelectMenuCallback select_menu_cb,
    DartYnFunctionCallback yn_cb,
    DartGetLineCallback getline_cb,
    DartAskNameCallback askname_cb,
    DartExitCallback exit_cb,
    DartNumberPadModeCallback number_pad_cb,
    DartCliparoundCallback cliparound_cb,
    DartPutMixedWithTileCallback putmixed_cb
) {
    FlutterCallbacksStruct cbs;
    cbs.create_cb = create_cb;
    cbs.clear_cb = clear_cb;
    cbs.display_cb = display_cb;
    cbs.destroy_cb = destroy_cb;
    cbs.curs_cb = curs_cb;
    cbs.putstr_cb = putstr_cb;
    cbs.glyph_cb = glyph_cb;
    cbs.input_cb = input_cb;
    cbs.start_menu_cb = start_menu_cb;
    cbs.add_menu_cb = add_menu_cb;
    cbs.end_menu_cb = end_menu_cb;
    cbs.select_menu_cb = select_menu_cb;
    cbs.yn_cb = yn_cb;
    cbs.getline_cb = getline_cb;
    cbs.askname_cb = askname_cb;
    cbs.exit_cb = exit_cb;
    cbs.number_pad_cb = number_pad_cb;
    cbs.cliparound_cb = cliparound_cb;
    cbs.putmixed_cb = putmixed_cb;
    cbs.newlevel_rest_cb = NULL;
    cbs.sound_event_cb = NULL;
    cbs.perm_invent_cb = NULL;
    cbs.anim_event_cb = NULL;
    RegisterFlutterCallbacksStruct(&cbs);
}

// Dart 側から結果を受け取る関数
NH_EXPORT void SendYnResultToC(int result) {
    g_yn_result = (char)result;
    g_yn_done = 1;
    debuglog("C core received YN result: %d (%c)", result, g_yn_result);
}

NH_EXPORT void SendGetLineResultToC(const char* result) {
    if (result) {
        strncpy(g_getline_result, result, sizeof(g_getline_result) - 1);
        g_getline_result[sizeof(g_getline_result) - 1] = '\0';
    } else {
        strcpy(g_getline_result, "\033");
    }
    g_getline_done = 1;
    debuglog("C core received GetLine result: %s", g_getline_result);
}

// 新階層リワード用コールバックおよび関数
static volatile int g_new_level_rest_done = 0;
static volatile int g_new_level_rest_reward_amount = 0;

NH_EXPORT void RegisterNewLevelRestCallback(DartNewLevelRestCallback cb) {
    g_new_level_rest_cb = cb;
    debuglog("NewLevelRestCallback registered.");
}

NH_EXPORT void SendNewLevelRestResultToC(int reward_amount) {
    g_new_level_rest_reward_amount = reward_amount;
    g_new_level_rest_done = 1;
    debuglog("C core received NewLevelRest result: %d", reward_amount);
}

static void flutter_apply_ad_reward(int amount) {
    boolean is_hp = (rn2(2) == 0);
    if (is_hp) {
        healup(amount, 0, FALSE, FALSE);
#ifdef NETHACK_JP
        u.uconduct.rested_by_ad++;
#endif
        pline("広告を見て休息した！体力(HP)が回復した。");
    } else {
        u.uen += amount;
        if (u.uen > u.uenmax)
            u.uen = u.uenmax;
        disp.botl = TRUE;
#ifdef NETHACK_JP
        u.uconduct.rested_by_ad++;
#endif
        pline("広告を見て休息した！魔力(Pw)が回復した。");
    }
}

void flutter_check_new_level_rest(void) {
#ifdef FLUTTER_WIN32
    return;
#else
    if (!g_new_level_rest_cb) return;

    g_new_level_rest_done = 0;
    g_new_level_rest_reward_amount = 0;

    g_new_level_rest_cb();

    while (!g_new_level_rest_done) {
        usleep(10000); // 10ms ブロック待機
    }

    if (g_new_level_rest_reward_amount > 0) {
        flutter_apply_ad_reward(g_new_level_rest_reward_amount);
    }
#endif
}


static void flutter_save_message(const char* msg) {
    if (!msg || !*msg || !strcmp(msg, "Restoring save file...") || !strcmp(msg, "セーブファイルを復元中...")) {
        return;
    }

    if (g_msg_history[g_msg_history_idx]) {
        free(g_msg_history[g_msg_history_idx]);
        g_msg_history[g_msg_history_idx] = NULL;
    }

    g_msg_history[g_msg_history_idx] = strdup(msg);
    if (g_msg_history[g_msg_history_idx]) {
        g_msg_history_idx = (g_msg_history_idx + 1) % FLUTTER_MSG_HISTORY_MAX;
        if (g_msg_history_count < FLUTTER_MSG_HISTORY_MAX) {
            g_msg_history_count++;
        }
    }
}

static char* flutter_getmsghistory(boolean init) {
    if (g_msg_history_count <= 0) {
        return 0;
    }

    if (init) {
        g_msg_history_iter =
            (g_msg_history_idx - g_msg_history_count + FLUTTER_MSG_HISTORY_MAX)
            % FLUTTER_MSG_HISTORY_MAX;
        return g_msg_history[g_msg_history_iter];
    }

    g_msg_history_iter = (g_msg_history_iter + 1) % FLUTTER_MSG_HISTORY_MAX;
    if (g_msg_history_iter == g_msg_history_idx) {
        return 0;
    }

    return g_msg_history[g_msg_history_iter];
}

static void flutter_putmsghistory(const char *msg, boolean restoring) {
    if (!msg) {
        return;
    }

    if (!restoring) {
        flutter_putstr(WIN_MESSAGE, ATR_NONE, msg);
        flutter_save_message(msg);
    }
}

// 拡張コマンド一覧の取得
NH_EXPORT const char* GetExtCmdsFlutter(void) {
    static char buf[16384] = {0};
    size_t used = 0;
    int i;
    int first = 1;

    buf[0] = '\0';

    for(i = 0; extcmdlist[i].ef_txt; i++)
    {
        int flgs = extcmdlist[i].flags;
        if(flgs & (CMD_NOT_AVAILABLE | INTERNALCMD))
            continue;
        if((flgs & WIZMODECMD) && !wizard)
            continue;
        if(strcmp(extcmdlist[i].ef_txt, "#") == 0 || strcmp(extcmdlist[i].ef_txt, "?") == 0)
            continue;

        {
            const char* cmd = extcmdlist[i].ef_txt;
            const char* desc = (extcmdlist[i].ef_desc && *extcmdlist[i].ef_desc)
                               ? convert_cp437_to_utf8(extcmdlist[i].ef_desc)
                               : "";
            int n = snprintf(
                buf + used,
                sizeof(buf) - used,
                "%s%s\t%s",
                first ? "" : "\n",
                cmd,
                desc
            );

            if (n < 0 || (size_t) n >= (sizeof(buf) - used)) {
                break;
            }
            used += (size_t) n;
        }

        first = 0;
    }

    return buf;
}

// Dart 側からキー入力を受け取る関数
NH_EXPORT void SendKeyToFlutter(int key) {
    /* DartHack: ブロッキング表示中は正規応答キー以外を Space (32) に正規化 */
    if (g_in_display_blocking && key != 32 && key != 27 && key != 10 && key != 13) {
        debuglog("SendKeyToFlutter: converting key %d to Space (32) during display blocking", key);
        key = 32;
    }
    g_last_received_key = key;
    g_anim_turn_id = g_input_request_id;
    g_key_available = 1;
    debuglog("C core received key: %d", key);
}

NH_EXPORT void SendKeysToFlutter(const int* keys, int len) {
    if (!keys || len <= 0) return;

    if (program_state.input_state != commandInp && len > 1 && keys[0] == '#') {
        debuglog("SendKeysToFlutter: converting extcmd '%c' (len=%d) to Space (32) during prompt (input_state=%d)",
                 keys[0], len, program_state.input_state);
        if (g_key_count < FLUTTER_MAX_KEYS) {
            g_key_queue[g_key_tail] = 32;
            g_key_tail = (g_key_tail + 1) % FLUTTER_MAX_KEYS;
            g_key_count++;
        }
        return;
    }

    int enqueued = 0;
    for (int i = 0; i < len; i++) {
        if (g_key_count >= FLUTTER_MAX_KEYS) {
            debuglog("SendKeysToFlutter: queue full, dropping key=%d (i=%d, queued=%d)", keys[i], i, enqueued);
            return;
        }
        g_key_queue[g_key_tail] = keys[i];
        g_key_tail = (g_key_tail + 1) % FLUTTER_MAX_KEYS;
        g_key_count++;
        enqueued++;
    }
    debuglog("C core received %d keys via SendKeysToFlutter (total queued=%d)", enqueued, g_key_count);
    if (enqueued > 1 && keys[0] == '#') {
        g_pending_extcmd_mode = 1;
        debuglog("SendKeysToFlutter: extcmd detected (len=%d, first='#'), set g_pending_extcmd_mode=1", enqueued);
    }
}

NH_EXPORT void SendShortcutToFlutter(const int* keys, int len) {
    if (!keys || len <= 0) return;

    if (program_state.input_state != commandInp && len > 1 && keys[0] == '#') {
        debuglog("SendShortcutToFlutter: converting extcmd shortcut '%c' (len=%d) to Space (32) during prompt (input_state=%d)",
                 keys[0], len, program_state.input_state);
        if (g_key_count < FLUTTER_MAX_KEYS) {
            g_key_queue[g_key_tail] = 32;
            g_key_tail = (g_key_tail + 1) % FLUTTER_MAX_KEYS;
            g_key_count++;
        }
        return;
    }

    int enqueued = 0;
    for (int i = 0; i < len; i++) {
        if (g_key_count >= FLUTTER_MAX_KEYS) {
            debuglog("SendShortcutToFlutter: queue full, dropping key=%d (i=%d, queued=%d)", keys[i], i, enqueued);
            return;
        }
        g_key_queue[g_key_tail] = keys[i];
        g_key_tail = (g_key_tail + 1) % FLUTTER_MAX_KEYS;
        g_key_count++;
        enqueued++;
    }
    if (enqueued > 1 && keys[0] == '#') {
        g_pending_extcmd_mode = 1;
        debuglog("SendShortcutToFlutter: extcmd shortcut detected (len=%d, first='#'), set g_pending_extcmd_mode=1", enqueued);
    }
}

void SetExtMenuFlutter(int enable) {
    iflags.extmenu = enable;
    __sync_synchronize();
    debuglog("SetExtMenuFlutter: iflags.extmenu = %d", enable);
}

#define FLUTTER_POSCMD_MENU           1
#define FLUTTER_POSCMD_ACTION         2
#define FLUTTER_POSCMD_SMART_ADJACENT 3

// Dart 側から PosCmd (座標クリック) を受け取る関数。
// マップタップ時の herecmdmenu/therecmdmenu 連動のために使用。
NH_EXPORT void SendPosCmdToFlutter(int x, int y, int mod) {
    if (g_poscmd_count >= FLUTTER_MAX_POSCMD) {
        debuglog("SendPosCmdToFlutter: queue full, dropping pos_cmd x=%d y=%d mod=%d", x, y, mod);
        return;
    }
    // mod == 2 または 3 (即時移動用) の場合、mouse2 に確実に mouseaction がバインドされていることを担保
    static int s_mousebtn2_ensured = 0;
    if ((mod == FLUTTER_POSCMD_ACTION || mod == FLUTTER_POSCMD_SMART_ADJACENT) && !s_mousebtn2_ensured) {
        bind_mousebtn(2, "mouseaction");
        s_mousebtn2_ensured = 1;
    }
    g_poscmd_queue[g_poscmd_tail].x = x;
    g_poscmd_queue[g_poscmd_tail].y = y;
    g_poscmd_queue[g_poscmd_tail].mod = mod;
    g_poscmd_tail = (g_poscmd_tail + 1) % FLUTTER_MAX_POSCMD;
    g_poscmd_count++;
    debuglog("C core received PosCmd: x=%d, y=%d, mod=%d (queued=%d)", x, y, mod, g_poscmd_count);
}

// Dart 側からメニューキャンセル通知を受け取る関数
NH_EXPORT void SendMenuCancel(void) {
    g_selected_menu_item = -1;
    g_selected_menu_count = -1;
    debuglog("C core received menu cancel");
}

// Dart 側からメニュー選択結果を受け取る関数
NH_EXPORT void SendMenuSelection(intptr_t ident, long count) {
    g_selected_menu_item = ident;
    g_selected_menu_items[0] = ident;
    g_selected_menu_counts[0] = count;
    g_selected_menu_count = 1;
    debuglog("C core received menu selection: %zd (count=%ld)", (ssize_t)ident, count);
}

NH_EXPORT void SendMenuSelectionsToC(const char* csv) {
    int count = 0;
    const char* p = csv;

    if (!csv) {
        g_selected_menu_count = -1;
        debuglog("C core received menu selections: CANCEL(null)");
        return;
    }

    while (*p && count < FLUTTER_MAX_SELECTED_MENU) {
        char* endptr;
        intptr_t v;

        while (*p == ',' || *p == ' ' || *p == '\t') {
            ++p;
        }
        if (!*p) {
            break;
        }

        v = (intptr_t)strtoll(p, &endptr, 10);
        if (endptr == p) {
            while (*p && *p != ',') {
                ++p;
            }
            continue;
        }

        long count_val = 1;
        p = endptr;
        if (*p == ':') {
            ++p;
            count_val = strtol(p, &endptr, 10);
            p = endptr;
        }

        g_selected_menu_items[count] = v;
        g_selected_menu_counts[count] = count_val;
        count++;

        while (*p && *p != ',') {
            ++p;
        }
        if (*p == ',') {
            ++p;
        }
    }

    g_selected_menu_count = count;
    debuglog("C core received menu selections count=%d", count);
}

// カウンタ取得関数
NH_EXPORT int GetFlutterInputRequestId(void) {
    return g_input_request_id;
}

NH_EXPORT int GetIsGameOver(void) {
    return program_state.gameover ? 1 : 0;
}

// ----------------------------------------------------
// ハイジャック用のスタブ・中継コールバック群
// ----------------------------------------------------

static void flutter_init_nhwindows(int* argc, char** argv) {
    debuglog("flutter_init_nhwindows called");
    iflags.window_inited = TRUE;
    iflags.menu_tab_sep = TRUE;
    iflags.sounds = TRUE;
    iflags.voices = TRUE;
    gc.chosen_soundlib = soundlib_androidsound;
    sysopt.check_save_uid = 0;
    bind_mousebtn(2, "mouseaction");
    reset_status_trackers(0);
    reset_autosave_state();
}

static void flutter_player_selection(void) {
    debuglog("flutter_player_selection called");
    
    int i, result;
    char pick4u = 'n', thisch, lastch = 0;
    int state = 0;
    winid win;
    anything any;
    menu_item *selected = 0;

    /* prevent an unnecessary prompt */
    rigid_role_checks();

    while(flags.initalign < 0)
    {
        if(state < 2)
        {
            if(!state)
                flags.initrole = -1;
            flags.initrace = -1;
            state = 0;
        }
        else
            state &= 1;
        flags.initgend = -1;
        flags.initalign = -1;

        /* Select a role */
        result = 1;
        if(flags.initrole < 0)
        {
            /* Prompt for a role */
            win = flutter_create_nhwindow(NHW_MENU);
            flutter_start_menu(win, MENU_BEHAVE_STANDARD);
            any.a_void = 0; /* zero out all bits */
            any.a_int = randrole(TRUE)+1;
            flutter_add_menu(win, &nul_glyphinfo, &any, '*', 0, ATR_NONE, NO_COLOR, g_language_is_jp ? "ランダム" : "Random", 0);
            for(i = 0; roles[i].name.m; i++)
            {
                if(ok_role(i, flags.initrace, flags.initgend, flags.initalign))
                {
                    any.a_int = i + 1; /* must be non-zero */
                    thisch = lowc(roles[i].name.m[0]);
                    if(thisch == lastch)
                        thisch = highc(thisch);
                    flutter_add_menu(win, &nul_glyphinfo, &any, thisch, 0, ATR_NONE, NO_COLOR, jp_role_name_for_display(i, flags.initgend >= 0 ? flags.initgend : (flags.female ? 1 : 0)), 0);
                    lastch = thisch;
                }
            }
            flutter_end_menu(win, g_language_is_jp ? "職業を選んでください" : "Pick a role");
            result = flutter_select_menu(win, PICK_ONE, &selected);
            flutter_destroy_nhwindow(win);

            if(result > 0)
                flags.initrole = selected[0].item.a_int - 1;
            free((genericptr_t)selected), selected = 0;
        }

        if(result <= 0)
        {
            clearlocks();
            flutter_exit_nhwindows("bye");
            nethack_exit(1);
        }

        /* Select a race, if necessary */
        if(flags.initrace < 0)
            flags.initrace = pick_race(flags.initrole, flags.initgend, flags.initalign, PICK_RIGID);

        result = 1;
        if(flags.initrace < 0)
        {
            win = flutter_create_nhwindow(NHW_MENU);
            flutter_start_menu(win, MENU_BEHAVE_STANDARD);
            any.a_void = 0; /* zero out all bits */
            any.a_int = randrace(flags.initrole)+1;
            flutter_add_menu(win, &nul_glyphinfo, &any, '*', 0, ATR_NONE, NO_COLOR, g_language_is_jp ? "ランダム" : "Random", 0);
            for(i = 0; races[i].noun; i++)
                if(ok_race(flags.initrole, i, flags.initgend, flags.initalign))
                {
                    any.a_int = i + 1; /* must be non-zero */
                    thisch = lowc(races[i].noun[0]);
                    if(thisch == lastch)
                        thisch = highc(thisch);
                    flutter_add_menu(win, &nul_glyphinfo, &any, thisch, 0, ATR_NONE, NO_COLOR, jp_race_noun_for_display(i), 0);
                    lastch = thisch;
                }
            flutter_end_menu(win, g_language_is_jp ? "種族を選んでください" : "Pick a race");
            result = flutter_select_menu(win, PICK_ONE, &selected);
            flutter_destroy_nhwindow(win);

            if(result > 0)
                flags.initrace = selected[0].item.a_int - 1;
            free((genericptr_t)selected), selected = 0;
        }

        if(result <= 0)
        {
            state = 0;
            continue;
        }
        state = 2;

        /* Select a gender, if necessary */
        if(flags.initgend < 0)
            flags.initgend = pick_gend(flags.initrole, flags.initrace, flags.initalign, PICK_RIGID);

        result = 1;
        if(flags.initgend < 0)
        {
            win = flutter_create_nhwindow(NHW_MENU);
            flutter_start_menu(win, MENU_BEHAVE_STANDARD);
            any.a_void = 0; /* zero out all bits */
            any.a_int = randgend(flags.initrole, flags.initrace)+1;
            flutter_add_menu(win, &nul_glyphinfo, &any, '*', 0, ATR_NONE, NO_COLOR, g_language_is_jp ? "ランダム" : "Random", 0);
            for(i = 0; i < ROLE_GENDERS; i++)
                if(ok_gend(flags.initrole, flags.initrace, i, flags.initalign))
                {
                    any.a_int = i + 1;
                    flutter_add_menu(win, &nul_glyphinfo, &any, "mf"[i], 0, ATR_NONE, NO_COLOR, g_language_is_jp ? (i == 0 ? "男性" : "女性") : (i == 0 ? "Male" : "Female"), 0);
                }
            flutter_end_menu(win, g_language_is_jp ? "性別を選んでください" : "Pick a gender");
            result = flutter_select_menu(win, PICK_ONE, &selected);
            flutter_destroy_nhwindow(win);

            if(result > 0)
                flags.initgend = selected[0].item.a_int - 1;
            free((genericptr_t)selected), selected = 0;
        }

        if(result <= 0)
        {
            state = 1;
            continue;
        }
        state = 3;

        /* Select an alignment, if necessary */
        if(flags.initalign < 0)
            flags.initalign = pick_align(flags.initrole, flags.initrace, flags.initgend, PICK_RIGID);

        result = 1;
        if(flags.initalign < 0)
        {
            win = flutter_create_nhwindow(NHW_MENU);
            flutter_start_menu(win, MENU_BEHAVE_STANDARD);
            any.a_void = 0; /* zero out all bits */
            any.a_int = randalign(flags.initrole, flags.initrace)+1;
            flutter_add_menu(win, &nul_glyphinfo, &any, '*', 0, ATR_NONE, NO_COLOR, g_language_is_jp ? "ランダム" : "Random", 0);
            for(i = 0; i < ROLE_ALIGNS; i++)
                if(ok_align(flags.initrole, flags.initrace, flags.initgend, i))
                {
                    any.a_int = i + 1;
                    flutter_add_menu(win, &nul_glyphinfo, &any, "lcn"[i], 0, ATR_NONE, NO_COLOR, g_language_is_jp ? (i == 0 ? "秩序" : (i == 1 ? "中立" : "混沌")) : (i == 0 ? "Lawful" : (i == 1 ? "Neutral" : "Chaotic")), 0);
                }
            flutter_end_menu(win, g_language_is_jp ? "属性（アライメント）を選んでください" : "Pick an alignment");
            result = flutter_select_menu(win, PICK_ONE, &selected);
            flutter_destroy_nhwindow(win);

            if(result > 0)
                flags.initalign = selected[0].item.a_int - 1;
            free((genericptr_t)selected), selected = 0;
        }

        if(result <= 0)
        {
            state = 2;
            continue;
        }
    }
}

extern char** get_saved_games(void);
extern void clearlocks(void);

static void flutter_askname(void) {
    debuglog("flutter_askname called: svp.plname='%s', g_askname_cb=%p", svp.plname, g_askname_cb);
    g_askname_result[0] = '\0';
    g_askname_done = 0;
    
    // セーブファイル一覧を取得してセミコロン区切りにする
    char** saves = get_saved_games();
    debuglog("flutter_askname: get_saved_games() returned saves pointer=%p", saves);
    char saves_buf[4096] = {0};
    int idx = 0;
    while (saves && saves[idx]) {
        debuglog("flutter_askname: saves[%d] = '%s'", idx, saves[idx]);
        if (idx > 0) {
            strncat(saves_buf, ";", sizeof(saves_buf) - strlen(saves_buf) - 1);
        }
        strncat(saves_buf, saves[idx], sizeof(saves_buf) - strlen(saves_buf) - 1);
        idx++;
    }
    
    if (g_askname_cb) {
        debuglog("flutter_askname calling g_askname_cb with saves='%s'", saves_buf);
        g_askname_cb(saves_buf, PL_NSIZ);
    } else {
        debuglog("flutter_askname: g_askname_cb is NULL! Fallback to Player");
        strncpy(svp.plname, "Player", sizeof(svp.plname) - 1);
        return;
    }
    
    while (!g_askname_done) {
        usleep(10000); // 10ms
    }
    
    debuglog("flutter_askname finished wait: result='%s', mode=%d", g_askname_result, g_askname_mode);
    
    if (g_askname_result[0] == '\033' || (unsigned char)g_askname_result[0] == 0x80 || g_askname_result[0] == '\0') {
        clearlocks();
        flutter_exit_nhwindows("bye");
        nethack_exit(1);
    }
    
    if (g_askname_mode == 1) {
        discover = TRUE;
        wizard = FALSE;
    } else if (g_askname_mode == 2) {
        wizard = TRUE;
        discover = FALSE;
        strncpy(svp.plname, "wizard", sizeof(svp.plname) - 1);
        svp.plname[sizeof(svp.plname) - 1] = '\0';
        set_playmode();
    } else {
        discover = FALSE;
        wizard = FALSE;
    }

    if (g_askname_mode != 2) {
        const char *name_ptr = g_askname_result;
        const char *prefix_jp = "[自動セーブ] ";
        const char *prefix_en = "[Autosave] ";
        size_t len_jp = strlen(prefix_jp);
        size_t len_en = strlen(prefix_en);

        if (strncmp(name_ptr, prefix_jp, len_jp) == 0) {
            name_ptr += len_jp;
        } else if (strncmp(name_ptr, prefix_en, len_en) == 0) {
            name_ptr += len_en;
        }
        strncpy(svp.plname, name_ptr, sizeof(svp.plname) - 1);
        svp.plname[sizeof(svp.plname) - 1] = '\0';
    }
}

static void flutter_exit_nhwindows(const char* str) {
    debuglog("flutter_exit_nhwindows: %s", str ? str : "NULL");
    reset_status_trackers(1);
    reset_autosave_state();
    iflags.window_inited = FALSE;
    if (g_exit_cb && !g_exit_notified) {
        g_exit_notified = 1;
        char* conv = str ? convert_cp437_to_utf8(str) : NULL;
        g_exit_cb(conv ? conv : (str ? str : ""));
    }
}

static void flutter_suspend_nhwindows(const char* str) {
    debuglog("flutter_suspend_nhwindows");
}

static void flutter_resume_nhwindows(void) {
    debuglog("flutter_resume_nhwindows");
}

static int g_next_win_id = 10; // 特殊ウィンドウIDと重複しないように10から開始

static winid flutter_create_nhwindow(int type) {
    debuglog("flutter_create_nhwindow type=%d", type);
    int winId = g_next_win_id++;
    if (g_create_window_cb) {
        g_create_window_cb(winId, type);
    }
    return (winid)winId;
}

static void flutter_clear_nhwindow(winid window) {
    debuglog("flutter_clear_nhwindow win=%d", window);
    if (window == WIN_MAP) {
        g_projectile_anim_active = 0;
        g_proj_has_seed = 0;
        reset_status_trackers(1);
    }
    if (g_clear_window_cb) {
        g_clear_window_cb((int)window);
    }
}

static void flutter_display_nhwindow(winid window, boolean blocking) {
    /* Match Android Java port behavior: non-map/status/message windows
       must block until acknowledged, otherwise text/help windows can be
       destroyed immediately after display_nhwindow(FALSE). */
    if (window != WIN_MESSAGE && window != WIN_STATUS && window != WIN_MAP) {
        blocking = TRUE;
    }

    debuglog("flutter_display_nhwindow win=%d, block=%d", window, blocking);
    if (g_display_window_cb) {
        g_display_window_cb((int)window, blocking ? 1 : 0, g_is_plain_text_dialog);
    }
    if (blocking) {
        if (window != WIN_MAP && window != WIN_STATUS) {
            g_in_display_blocking = 1;
        }
        if (program_state.savefile_completed > 0 && window == WIN_MESSAGE) {
            debuglog("flutter_display_nhwindow: auto-bypassing nhgetch for save completed display");
            g_in_display_blocking = 0;
            /* DartHack: バイパス時も WIN_MESSAGE のブロッキング終了を Dart 側へ同期 */
            if (g_display_window_cb) {
                g_display_window_cb((int)window, 0, g_is_plain_text_dialog);
            }
            return;
        }
        flutter_nhgetch();
        g_in_display_blocking = 0;
        /* DartHack: WIN_MESSAGE のブロッキング終了を Dart 側へ必ず同期し --MORE-- 残存を防ぐ */
        if (window == WIN_MESSAGE && g_display_window_cb) {
            g_display_window_cb((int)window, 0, g_is_plain_text_dialog);
        }
    }
}

static void flutter_destroy_nhwindow(winid window) {
    debuglog("flutter_destroy_nhwindow win=%d", window);
    if (WIN_INVEN != WIN_ERR && window == WIN_INVEN) {
        g_perminv_initial_synced = 0;
        if (g_perm_invent_cb) {
            g_perm_invent_cb(PERMINV_EVT_CLEAR, "");
        }
        return;
    }
    if (g_destroy_window_cb) {
        g_destroy_window_cb((int)window);
    }
}

static void flutter_display_file(const char *name, boolean complain) {
    debuglog("flutter_display_file: %s, complain=%d", name ? name : "NULL", complain);

    dlb *f = (dlb *) 0;
    char buf[BUFSZ];
    char name_jp[512];

    flutter_clear_nhwindow(WIN_MESSAGE);

    if (g_language_is_jp && name && !strstr(name, "_jp") && (strlen(name) + 3 < sizeof name_jp)) {
        Strcpy(name_jp, name);
        Strcat(name_jp, "_jp");
        f = dlb_fopen(name_jp, "r");
    }
    if (!f && name) {
        f = dlb_fopen(name, "r");
    }

    if (f) {
        winid datawin = flutter_create_nhwindow(NHW_TEXT);
        boolean empty = TRUE;

        while (dlb_fgets(buf, BUFSZ, f)) {
            int len = (int) strlen(buf);
            while (len > 0 && (buf[len - 1] == '\r' || buf[len - 1] == '\n')) {
                buf[--len] = '\0';
            }
            if (strchr(buf, '\t') != NULL) {
                (void) tabexpand(buf);
            }
            empty = FALSE;
            flutter_putstr(datawin, ATR_NONE, buf);
        }
        (void) dlb_fclose(f);
        if (!empty) {
            flutter_display_nhwindow(datawin, TRUE);
        }
        flutter_destroy_nhwindow(datawin);
    } else if (complain) {
        flutter_putstr(WIN_MESSAGE, ATR_NONE, "ファイルを開けませんでした.");
    }
}

static void flutter_curs(winid window, int x, int y) {
    if (g_curs_cb) {
        g_curs_cb((int)window, x, y);
    }
}

// プレイヤー位置 (u.ux, u.uy) を Dart 側に通知する cliparound 実装。
// マップ上の主人公タップ検出 (#herecmdmenu 連動) のために必要。
static void flutter_cliparound(int x, int y) {
    if (g_last_hero_x < 0 && isok(u.ux, u.uy)) {
        g_last_hero_x = (int) u.ux;
        g_last_hero_y = (int) u.uy;
    }
    if (g_cliparound_cb) {
        // (x, y) はフォーカス座標、続いてプレイヤー位置 (u.ux, u.uy) を渡す。
        // Dart 側の _mapGrid およびタップ座標 (_mapLocalToTile) は flutter_print_glyph と同じく
        // C コアのダンジョン座標系 (x: 1..COLNO-1, y: 0..ROWNO-1) をそのまま使用する。
        g_cliparound_cb(x, y, (int) u.ux, (int) u.uy);
    }
}

static char g_topten_capture_buf[32768];
static int g_is_topten_capturing = 0;

static void flutter_putstr(winid window, int attr, const char* str) {
    if (g_is_topten_capturing) {
        if (str) {
            char* conv = convert_cp437_to_utf8(str);
            const char* target = conv ? conv : str;
            if (strlen(g_topten_capture_buf) + strlen(target) + 2 < sizeof(g_topten_capture_buf)) {
                strcat(g_topten_capture_buf, target);
                strcat(g_topten_capture_buf, "\n");
            }
        }
        return;
    }
    debuglog("flutter_putstr [%d]: %s", window, str);
    if ((int) window == WIN_MESSAGE && str) {
        /* NetHackJP: ATR_NOHISTORY 付き putstr (farlook 説明など)
         * は C 側履歴 (^P 用) にも積まず Dart 側の topline にだけ
         * 表示する。 */
        if (!(attr & ATR_NOHISTORY)) {
            flutter_save_message(str);
        }
    }
    if (g_putstr_cb && str) {
        char* conv = convert_cp437_to_utf8(str);
        int final_attr = attr;
        if (g_in_input_prompt) {
            final_attr |= 0x8000;
        }
        g_putstr_cb((int)window, final_attr, conv ? conv : str);
    }
}

void flutter_putmixed_with_tile(winid window, int attr, int tile, const char* str) {
    debuglog("flutter_putmixed_with_tile [%d, attr=%d, tile=%d]: %s", window, attr, tile, str);
    if (!str) {
        return;
    }
    /* \GXXXXNNNN (encglyph() 由来) を showsym 1 文字 (CP437) に
     * デコードしてから UTF-8 変換する。 pager.c の outbuf には \G
     * 以外の特殊シーケンス (\033 ANSI 等) は含まれないため、
     * decode_mixed はそのまま使える。 */
    char decoded[BUFSZ];
    decode_mixed(decoded, str);
    if ((int) window == WIN_MESSAGE) {
        /* NetHackJP: ATR_NOHISTORY 付き putmixed も C 側履歴を skip。
         * 現在は farlook 説明 (pager.c:2288) と autodescribe
         * (getpos.c:652) が該当。 */
        if (!(attr & ATR_NOHISTORY)) {
            flutter_save_message(decoded);
        }
    }
    if (g_putmixed_cb) {
        char* conv = convert_cp437_to_utf8(decoded);
        int final_attr = attr;
        if (g_in_input_prompt) {
            final_attr |= 0x8000;
        }
        g_putmixed_cb((int)window, final_attr, tile, conv ? conv : decoded);
    }
}

static void flutter_raw_print(const char* str) {
    if (g_is_topten_capturing) {
        if (str) {
            char* conv = convert_cp437_to_utf8(str);
            const char* target = conv ? conv : str;
            if (strlen(g_topten_capture_buf) + strlen(target) + 2 < sizeof(g_topten_capture_buf)) {
                strcat(g_topten_capture_buf, target);
                strcat(g_topten_capture_buf, "\n");
            }
        }
        return;
    }
    debuglog("flutter_raw_print: %s", str ? str : "NULL");
    if (str) {
        flutter_save_message(str);
    }
    if (g_putstr_cb && str) {
        char* conv = convert_cp437_to_utf8(str);
        g_putstr_cb(WIN_MESSAGE, ATR_NONE, conv ? conv : str);
    }
}

static void flutter_raw_print_bold(const char* str) {
    if (g_is_topten_capturing) {
        if (str) {
            char* conv = convert_cp437_to_utf8(str);
            const char* target = conv ? conv : str;
            if (strlen(g_topten_capture_buf) + strlen(target) + 2 < sizeof(g_topten_capture_buf)) {
                strcat(g_topten_capture_buf, target);
                strcat(g_topten_capture_buf, "\n");
            }
        }
        return;
    }
    debuglog("flutter_raw_print_bold: %s", str ? str : "NULL");
    if (str) {
        flutter_save_message(str);
    }
    if (g_putstr_cb && str) {
        char* conv = convert_cp437_to_utf8(str);
        g_putstr_cb(WIN_MESSAGE, ATR_BOLD, conv ? conv : str);
    }
}

static int flutter_doprev_message(void) {
    winid wid;

    wid = flutter_create_nhwindow(NHW_MENU);
    if (!wid) {
        return 0;
    }

    set_flutter_plain_text_dialog(1);

    if (g_msg_history_count <= 0) {
        flutter_putstr(wid, ATR_NONE, "メッセージ履歴はまだありません.");
    } else {
        int start = (g_msg_history_idx - g_msg_history_count + FLUTTER_MSG_HISTORY_MAX)
                    % FLUTTER_MSG_HISTORY_MAX;
        flutter_putstr(wid, ATR_NONE, "メッセージ履歴:");
        flutter_putstr(wid, ATR_NONE, "");
        for (int i = 0; i < g_msg_history_count; i++) {
            int idx = (start + i) % FLUTTER_MSG_HISTORY_MAX;
            if (g_msg_history[idx] && *g_msg_history[idx]) {
                flutter_putstr(wid, ATR_NONE, g_msg_history[idx]);
            }
        }
    }

    flutter_display_nhwindow(wid, TRUE);
    set_flutter_plain_text_dialog(0);
    flutter_destroy_nhwindow(wid);
    return 0;
}

static void flutter_number_pad(int state) {
    debuglog("flutter_number_pad: state=%d", state);
    if (g_number_pad_mode_cb) {
        g_number_pad_mode_cb(state);
    }
}

static void flutter_delay_output(void) {
    /* アニメーション再生中の飛び道具待機や、入力キューに次の操作が到着している場合は即スキップ */
    if ((g_anim_enabled && g_projectile_anim_active)
        || g_key_count > 0 || g_poscmd_count > 0) {
        return;
    }
    usleep(50000);
}

static int g_autosave_enabled = 1;
static int g_autosave_interval = 50;
static long g_last_autosave_turn = -1;
static volatile int g_autosave_requested = 0;
static int g_last_autosave_level = -1;

static void reset_autosave_state(void) {
    g_last_autosave_turn = -1;
    g_autosave_requested = 0;
    g_last_autosave_level = -1;
}

static void check_and_perform_autosave(void) {
    if (!g_autosave_enabled || !program_state.something_worth_saving)
        return;

    if (program_state.gameover || u.uhp <= 0 || program_state.panicking || In_tutorial(&u.uz))
        return;

    if (program_state.input_state != commandInp)
        return;

    int cur_level = ledger_no(&u.uz);
    long cur_turn = svm.moves;

    int should_save = 0;

    if (g_autosave_requested) {
        should_save = 1;
        g_autosave_requested = 0;
    } else if (g_last_autosave_level > 0 && cur_level != g_last_autosave_level) {
        should_save = 1;
    } else if (g_autosave_interval > 0 && g_last_autosave_turn >= 0 &&
               (cur_turn - g_last_autosave_turn >= g_autosave_interval)) {
        should_save = 1;
    }

    if (g_last_autosave_level <= 0)
        g_last_autosave_level = cur_level;
    if (g_last_autosave_turn < 0)
        g_last_autosave_turn = cur_turn;

    if (should_save) {
        g_last_autosave_level = cur_level;
        g_last_autosave_turn = cur_turn;
        debuglog("check_and_perform_autosave: triggering do_autosave() at turn %ld, level %d", cur_turn, cur_level);
        do_autosave();
    }
}

static char g_pending_symset[BUFSZ] = {0};
static volatile int g_symset_change_requested = 0;
static char g_pending_roguesymset[BUFSZ] = {0};
static volatile int g_roguesymset_change_requested = 0;

NH_EXPORT void RequestSymsetChangeFlutter(const char *symset_name, int is_rogue) {
    if (!symset_name) return;
    if (is_rogue) {
        strncpy(g_pending_roguesymset, symset_name, sizeof(g_pending_roguesymset) - 1);
        g_pending_roguesymset[sizeof(g_pending_roguesymset) - 1] = '\0';
        g_roguesymset_change_requested = 1;
        debuglog("RequestSymsetChangeFlutter: queued roguesymset '%s'", g_pending_roguesymset);
    } else {
        strncpy(g_pending_symset, symset_name, sizeof(g_pending_symset) - 1);
        g_pending_symset[sizeof(g_pending_symset) - 1] = '\0';
        g_symset_change_requested = 1;
        debuglog("RequestSymsetChangeFlutter: queued symset '%s'", g_pending_symset);
    }
}

static void apply_symset_internal(const char *target_symset, int is_rogue) {
    int which_set = is_rogue ? ROGUESET : PRIMARYSET;
    clear_symsetentry(which_set, TRUE);
    if (is_rogue) {
        init_rogue_symbols();
    } else {
        init_primary_symbols();
    }

    if (target_symset && *target_symset && strcmpi(target_symset, "default") != 0) {
        gs.symset[which_set].name = dupstr(target_symset);
        if (!glyphname_hash_indices_loaded()) {
            populate_glyphname_hash_indices();
        }
        if (!read_sym_file(which_set)) {
            clear_symsetentry(which_set, TRUE);
        }
        if (glyphname_hash_indices_loaded()) {
            empty_glyphname_hash_indices();
        }
    }

    switch_symbols(TRUE);
    if (Is_rogue_level(&u.uz)) {
        if (is_rogue) assign_graphics(ROGUESET);
    } else if (!is_rogue) {
        assign_graphics(PRIMARYSET);
    }
    reset_glyphmap(gm_symchange);
    apply_customizations(which_set, (do_custom_symbols | do_custom_colors));
    clear_glyph_buffer();
    reglyph_darkroom();
}

static void check_and_apply_pending_symset(void) {
    if (!program_state.something_worth_saving || program_state.gameover)
        return;

    int did_change = 0;
    if (g_symset_change_requested) {
        g_symset_change_requested = 0;
        debuglog("check_and_apply_pending_symset: applying symset '%s'", g_pending_symset);
        apply_symset_internal(g_pending_symset, 0);
        did_change = 1;
    }
    if (g_roguesymset_change_requested) {
        g_roguesymset_change_requested = 0;
        debuglog("check_and_apply_pending_symset: applying roguesymset '%s'", g_pending_roguesymset);
        apply_symset_internal(g_pending_roguesymset, 1);
        did_change = 1;
    }

    if (did_change && iflags.window_inited && WIN_MAP != WIN_ERR) {
        docrt();
        flush_screen(1);
    }
}

// ステータスレイアウト種別（ステップ2追加）
#define FLUTTER_STATUS_LAYOUT_STANDARD 0
#define FLUTTER_STATUS_LAYOUT_SINGLE_ALL 1
#define FLUTTER_STATUS_LAYOUT_SINGLE_COMPACT 2

// ステータスオプション変更のペンディング状態（ステップ1・ステップ2リアルタイム反映用）
static volatile int g_status_opts_change_requested = 0;
static int g_pending_opt_hitpointbar = 1;
static int g_pending_opt_hilite_status = 1;
static int g_pending_opt_time = 1;
static int g_pending_opt_showexp = 1;
static int g_pending_opt_statuslines = 2;
static int g_pending_opt_weaponstatus = 0;
static int g_pending_opt_armorstatus = 0;
static int g_pending_opt_terrainstatus = 0;
static int g_pending_opt_status_layout = FLUTTER_STATUS_LAYOUT_STANDARD;
static int g_flutter_hilite_status_enabled = 1;
static int g_flutter_status_layout = FLUTTER_STATUS_LAYOUT_STANDARD;

static int clamp_status_layout(int layout) {
    if (layout < FLUTTER_STATUS_LAYOUT_STANDARD || layout > FLUTTER_STATUS_LAYOUT_SINGLE_COMPACT) {
        return FLUTTER_STATUS_LAYOUT_STANDARD;
    }
    return layout;
}

// ゲーム開始前（ready時）などにレイアウトモードだけ先に設定するためのエントリポイント
NH_EXPORT void SetStatusLayoutFlutter(int layout) {
    int normalized = clamp_status_layout(layout);
    g_flutter_status_layout = normalized;
    g_pending_opt_status_layout = normalized;
    debuglog("SetStatusLayoutFlutter: layout=%d", normalized);
}

NH_EXPORT void RequestStatusOptionsChangeFlutter(
    int hitpointbar,
    int hilite_status,
    int time_opt,
    int showexp,
    int statuslines,
    int weaponstatus,
    int armorstatus,
    int terrainstatus,
    int status_layout
) {
    g_pending_opt_hitpointbar = hitpointbar ? 1 : 0;
    g_pending_opt_hilite_status = hilite_status ? 1 : 0;
    g_pending_opt_time = time_opt ? 1 : 0;
    g_pending_opt_showexp = showexp ? 1 : 0;
    g_pending_opt_statuslines = (statuslines >= 3) ? 3 : 2;
    g_pending_opt_weaponstatus = weaponstatus ? 1 : 0;
    g_pending_opt_armorstatus = armorstatus ? 1 : 0;
    g_pending_opt_terrainstatus = terrainstatus ? 1 : 0;
    g_pending_opt_status_layout = clamp_status_layout(status_layout);
    g_status_opts_change_requested = 1;
    debuglog("RequestStatusOptionsChangeFlutter: hpbar=%d hilite=%d time=%d exp=%d lines=%d wep=%d arm=%d ter=%d layout=%d",
             g_pending_opt_hitpointbar, g_pending_opt_hilite_status,
             g_pending_opt_time, g_pending_opt_showexp,
             g_pending_opt_statuslines, g_pending_opt_weaponstatus,
             g_pending_opt_armorstatus, g_pending_opt_terrainstatus,
             g_pending_opt_status_layout);
}

static void check_and_apply_pending_status_options(void) {
    if (!g_status_opts_change_requested) return;
    g_status_opts_change_requested = 0;

    iflags.wc2_hitpointbar = g_pending_opt_hitpointbar ? TRUE : FALSE;
    g_flutter_hilite_status_enabled = g_pending_opt_hilite_status ? 1 : 0;
    flags.time = g_pending_opt_time ? TRUE : FALSE;
    flags.showexp = g_pending_opt_showexp ? TRUE : FALSE;
    iflags.wc2_statuslines = (g_pending_opt_statuslines >= 3) ? 3 : 2;
    flags.weaponstatus = g_pending_opt_weaponstatus ? TRUE : FALSE;
    flags.armorstatus = g_pending_opt_armorstatus ? TRUE : FALSE;
    flags.terrainstatus = g_pending_opt_terrainstatus ? TRUE : FALSE;
    g_flutter_status_layout = g_pending_opt_status_layout;

    if (flags.terrainstatus) {
        classify_terrain();
    }
    if (iflags.window_inited && gb.blinit) {
        status_initialize(REASSESS_ONLY);
        bot();
    }
}

static void flutter_update_inventory(int status);

NH_EXPORT void flutter_set_perm_invent(int enabled) {
    g_pending_perm_invent_val = enabled ? 1 : 0;
    g_pending_perm_invent_update = 1;
    debuglog("flutter_set_perm_invent queued: enabled=%d", g_pending_perm_invent_val);
}

NH_EXPORT void flutter_trigger_item_action(int invlet) {
    if (invlet > 0 && invlet < 128) {
        g_pending_item_action_let = invlet;
        debuglog("flutter_trigger_item_action queued: invlet='%c' (%d)", (char)invlet, invlet);
    }
}

static int check_and_apply_pending_perm_invent(void) {
    if (g_pending_perm_invent_update) {
        g_pending_perm_invent_update = 0;
        iflags.perm_invent = g_pending_perm_invent_val ? TRUE : FALSE;
        if (iflags.perm_invent && iflags.perminv_mode == InvOptNone) {
            iflags.perminv_mode = InvOptOn;
        }
        if (program_state.in_moveloop) {
            flutter_update_inventory(0);
        } else if (!iflags.perm_invent && g_perm_invent_cb) {
            g_perminv_initial_synced = 0;
            g_perm_invent_cb(PERMINV_EVT_CLEAR, "");
        }
    }

    if (program_state.in_moveloop && iflags.perm_invent && !g_perminv_initial_synced) {
        flutter_update_inventory(0);
    }

    if (g_pending_item_action_let != 0) {
        int let = g_pending_item_action_let;
        g_pending_item_action_let = 0;
        if (program_state.in_moveloop && program_state.input_state == commandInp && !g_in_display_blocking) {
            extern void cmdq_add_key(int q, char key);
            cmdq_add_key(0 /* CQ_CANNED */, (char)let);
            g_key_available = 1;
            g_last_received_key = 'i';
            debuglog("check_and_apply_pending_perm_invent: dispatching item action for '%c'", (char)let);
            return 'i';
        }
    }
    return 0;
}

// ユーザー入力待ち (キー取得)
static int flutter_nhgetch(void) {
    debuglog("flutter_nhgetch called. Waiting for key...");

    check_and_perform_autosave();
    check_and_apply_pending_symset();
    check_and_apply_pending_status_options();
    {
        int injected = check_and_apply_pending_perm_invent();
        if (injected != 0) {
            return injected;
        }
    }

    if (g_poscmd_count > 0) {
        if (g_in_display_blocking) {
            /* DartHack: ブロッキング表示中のマップタップは解除のみに消費しキューを全クリア */
            g_poscmd_head = 0;
            g_poscmd_tail = 0;
            g_poscmd_count = 0;
            g_pending_poscmd = 0;
            g_key_available = 1;
            g_last_received_key = 32;
            g_anim_turn_id = g_input_request_id;
            debuglog("flutter_nhgetch: consumed PosCmd queue as Space (32) during display blocking");
            return 32;
        }
        PosCmdEntry cmd = g_poscmd_queue[g_poscmd_head];
        g_poscmd_head = (g_poscmd_head + 1) % FLUTTER_MAX_POSCMD;
        g_poscmd_count--;
        g_pending_poscmd_x = cmd.x;
        g_pending_poscmd_y = cmd.y;
        g_pending_poscmd_mod = cmd.mod;
        g_pending_poscmd = 1;
        g_key_available = 1;
        g_last_received_key = 0;
        g_anim_turn_id = g_input_request_id;
        debuglog("flutter_nhgetch: forwarded PosCmd to pending x=%d y=%d mod=%d (remaining=%d)",
                 cmd.x, cmd.y, cmd.mod, g_poscmd_count);
        return 0;
    }

    if (g_in_display_blocking) {
        if (g_key_count > 0) {
            int key = g_key_queue[g_key_head];
            int resolved = (key == 32 || key == 27 || key == 10 || key == 13) ? key : 32;
            /* DartHack: ブロッキング表示中の複数キーは残余を全クリアして誤爆を防ぐ */
            g_key_head = 0;
            g_key_tail = 0;
            g_key_count = 0;
            g_pending_extcmd_mode = 0;
            g_key_available = 1;
            g_last_received_key = resolved;
            g_anim_turn_id = g_input_request_id;
            debuglog("flutter_nhgetch: resolved queued key %d -> %d and cleared queue during display blocking",
                     key, resolved);
            return resolved;
        }
    }

    if (g_key_count > 0) {
        int key = g_key_queue[g_key_head];
        if (program_state.input_state != commandInp && (key == '#' || g_pending_extcmd_mode)) {
            debuglog("flutter_nhgetch: converting extcmd key '%c' to Space (32) during prompt (input_state=%d, remaining=%d)",
                     key, program_state.input_state, g_key_count);
            g_key_head = 0;
            g_key_tail = 0;
            g_key_count = 0;
            g_pending_extcmd_mode = 0;
            g_key_available = 1;
            g_last_received_key = 32;
            g_anim_turn_id = g_input_request_id;
            return 32;
        } else {
            g_key_head = (g_key_head + 1) % FLUTTER_MAX_KEYS;
            g_key_count--;
            g_key_available = 1;
            g_last_received_key = key;
            g_anim_turn_id = g_input_request_id;
            debuglog("flutter_nhgetch: dispatched from key queue: %d (remaining=%d)", key, g_key_count);
            return key;
        }
    }

    g_input_request_id++;
    g_key_available = 0;

    /* 正規の入力待ち直前で全状態変化テキストと持続マイクロ演出を1回だけ同期 */
    if (program_state.in_moveloop && !program_state.gameover
        && !g_in_display_blocking && !gv.vision_full_recalc) {
        sync_statuses_at_turn_boundary();
    }

    if (g_dart_notify_input_cb) {
        g_dart_notify_input_cb(g_input_request_id, (int)program_state.input_state);
    }

    while (!g_key_available) {
        check_and_perform_autosave();
        check_and_apply_pending_symset();
        check_and_apply_pending_status_options();
        {
            int injected = check_and_apply_pending_perm_invent();
            if (injected != 0) {
                return injected;
            }
        }
        if (g_poscmd_count > 0) {
            if (g_in_display_blocking) {
                /* DartHack: ブロッキング表示中のマップタップは解除のみに消費しキューを全クリア */
                g_poscmd_head = 0;
                g_poscmd_tail = 0;
                g_poscmd_count = 0;
                g_pending_poscmd = 0;
                g_key_available = 1;
                g_last_received_key = 32;
                g_anim_turn_id = g_input_request_id;
                debuglog("flutter_nhgetch (wait loop): consumed PosCmd queue as Space (32) during display blocking");
                return 32;
            }
            PosCmdEntry cmd = g_poscmd_queue[g_poscmd_head];
            g_poscmd_head = (g_poscmd_head + 1) % FLUTTER_MAX_POSCMD;
            g_poscmd_count--;
            g_pending_poscmd_x = cmd.x;
            g_pending_poscmd_y = cmd.y;
            g_pending_poscmd_mod = cmd.mod;
            g_pending_poscmd = 1;
            g_key_available = 1;
            g_last_received_key = 0;
            g_anim_turn_id = g_input_request_id;
            debuglog("flutter_nhgetch: forwarded PosCmd from wait loop x=%d y=%d mod=%d (remaining=%d)",
                     cmd.x, cmd.y, cmd.mod, g_poscmd_count);
            return 0;
        }
        if (g_key_count > 0) {
            int key = g_key_queue[g_key_head];
            if (g_in_display_blocking) {
                int resolved = (key == 32 || key == 27 || key == 10 || key == 13) ? key : 32;
                /* DartHack: ブロッキング表示中の複数キーは残余を全クリアして誤爆を防ぐ */
                g_key_head = 0;
                g_key_tail = 0;
                g_key_count = 0;
                g_pending_extcmd_mode = 0;
                g_key_available = 1;
                g_last_received_key = resolved;
                g_anim_turn_id = g_input_request_id;
                if (resolved == 27) {
                    g_poscmd_count = 0;
                    g_poscmd_head = 0;
                    g_poscmd_tail = 0;
                    g_pending_poscmd = 0;
                }
                debuglog("flutter_nhgetch (wait loop): resolved queued key %d -> %d and cleared queue during display blocking",
                         key, resolved);
                return resolved;
            }
            if (program_state.input_state != commandInp && (key == '#' || g_pending_extcmd_mode)) {
                debuglog("flutter_nhgetch (wait loop): converting extcmd key '%c' to Space (32) during prompt (input_state=%d)",
                         key, program_state.input_state);
                g_key_head = 0;
                g_key_tail = 0;
                g_key_count = 0;
                g_pending_extcmd_mode = 0;
                g_key_available = 1;
                g_last_received_key = 32;
                g_anim_turn_id = g_input_request_id;
                return 32;
            }
            g_key_head = (g_key_head + 1) % FLUTTER_MAX_KEYS;
            g_key_count--;
            g_key_available = 1;
            g_last_received_key = key;
            g_anim_turn_id = g_input_request_id;
            if (key == 27) {
                g_poscmd_count = 0;
                g_poscmd_head = 0;
                g_poscmd_tail = 0;
                g_pending_poscmd = 0;
            }
            debuglog("flutter_nhgetch: dispatched from key queue in wait loop: %d (remaining=%d)", key, g_key_count);
            return key;
        }
        usleep(10000);
    }

    if (g_last_received_key == 27) {
        g_poscmd_count = 0;
        g_poscmd_head = 0;
        g_poscmd_tail = 0;
        g_pending_poscmd = 0;
    }
    g_anim_turn_id = g_input_request_id;
    debuglog("flutter_nhgetch returning key: %d (turnId=%d)", g_last_received_key, g_anim_turn_id);
    return g_last_received_key;
}

// 即時移動設定時の隣接マス判定 (mod == 3: FLUTTER_POSCMD_SMART_ADJACENT)
// 移動可能な床や敵、ペットなら CLICK_2 (即時アクション)、
// 友好的モンスター、扉、発見済みの罠、大岩、危険地形、壁なら CLICK_1 (メニュー表示) に変換する。
static int resolve_smart_adjacent_mod(coordxy x, coordxy y) {
    if (!isok(x, y) || (x == u.ux && y == u.uy)) {
        return FLUTTER_POSCMD_MENU;
    }
    // 2マス以上離れている場合（安全ガード）
    if (dist2(x, y, u.ux, u.uy) > 2) {
        return FLUTTER_POSCMD_ACTION;
    }

    // 1. 未探索の暗闇: CLICK_2 (歩いてみる)
    if (levl[x][y].seenv == 0 || glyph_at(x, y) == GLYPH_UNEXPLORED) {
        return FLUTTER_POSCMD_ACTION;
    }

    // 2. モンスター / 見えない何か
    struct monst *mtmp = m_at(x, y);
    if (mtmp && canspotmon(mtmp)) {
        if (mtmp->mtame) {
            return FLUTTER_POSCMD_ACTION; // ペット: そのまま位置を入れ替える
        }
        if (mtmp->mpeaceful) {
            return FLUTTER_POSCMD_MENU;   // 友好的モンスター: 誤攻撃防止のためメニュー表示
        }
        return FLUTTER_POSCMD_ACTION;     // 敵対モンスター: そのまま攻撃
    }
    if (glyph_is_invisible(glyph_at(x, y))) {
        return FLUTTER_POSCMD_ACTION;     // 見えない何か (I): そのまま攻撃
    }

    // 3. 発見済みの罠: メニュー表示
    struct trap *ttmp = t_at(x, y);
    if (ttmp && ttmp->tseen) {
        return FLUTTER_POSCMD_MENU;
    }

    // 4. 巨大な岩: メニュー表示
    if (levl[x][y].glyph == objnum_to_glyph(BOULDER)) {
        return FLUTTER_POSCMD_MENU;
    }

    // 5. 扉（開閉・施錠問わず扉すべて）: メニュー表示
    if (IS_DOOR(levl[x][y].typ)) {
        return FLUTTER_POSCMD_MENU;
    }

    // 6. 注意が必要な地形（水・溶岩・氷・穴・跳ね橋・空中・雲）: メニュー表示
    if (is_pool(x, y) || is_lava(x, y) || is_ice(x, y) || IS_DRAWBRIDGE(levl[x][y].typ)
        || levl[x][y].typ == AIR || levl[x][y].typ == CLOUD) {
        return FLUTTER_POSCMD_MENU;
    }

    // 7. 壁・岩など通れない場所: メニュー表示（「隠し扉を探す」等）
    if (!test_move(u.ux, u.uy, x - u.ux, y - u.uy, TEST_MOVE)) {
        return FLUTTER_POSCMD_MENU;
    }

    // 8. それ以外（通常の床・通路、および階段・はしご・泉・祭壇・シンク・玉座などの乗っても安全な設備）: CLICK_2 (1歩移動)
    return FLUTTER_POSCMD_ACTION;
}

static int flutter_nh_poskey(coordxy* x, coordxy* y, int* event) {
    // まず PosCmd キューにエントリがあれば、それを優先的に消費する。
    if (g_poscmd_count > 0) {
        PosCmdEntry cmd = g_poscmd_queue[g_poscmd_head];
        g_poscmd_head = (g_poscmd_head + 1) % FLUTTER_MAX_POSCMD;
        g_poscmd_count--;
        g_anim_turn_id = g_input_request_id;
        *x = (coordxy) cmd.x;
        *y = (coordxy) cmd.y;
        if (program_state.input_state == getposInp) {
            *event = FLUTTER_POSCMD_MENU;
        } else if (cmd.mod == FLUTTER_POSCMD_SMART_ADJACENT) {
            *event = resolve_smart_adjacent_mod(*x, *y);
        } else {
            *event = cmd.mod;
        }
        debuglog("flutter_nh_poskey: dispatched PosCmd x=%d y=%d mod=%d (resolved=%d, remaining=%d)",
                 cmd.x, cmd.y, cmd.mod, *event, g_poscmd_count);
        return 0; // 0 = クリックイベント (readchar_core で click_to_cmd 経由)
    }
    // 既に nhgetch が PosCmd を消費して pending に積んでいるケース。
    // (readchar_core は nhgetch 戻り値 0 だけでは x/y/mod を取り出せない
    //  ため、次の readchar サイクル (= 次の nh_poskey 呼び出し) で復元する。)
    if (g_pending_poscmd) {
        g_pending_poscmd = 0;
        *x = (coordxy) g_pending_poscmd_x;
        *y = (coordxy) g_pending_poscmd_y;
        if (program_state.input_state == getposInp) {
            *event = FLUTTER_POSCMD_MENU;
        } else if (g_pending_poscmd_mod == FLUTTER_POSCMD_SMART_ADJACENT) {
            *event = resolve_smart_adjacent_mod(*x, *y);
        } else {
            *event = g_pending_poscmd_mod;
        }
        debuglog("flutter_nh_poskey: restored pending PosCmd x=%d y=%d mod=%d (resolved=%d)",
                 g_pending_poscmd_x, g_pending_poscmd_y, g_pending_poscmd_mod, *event);
        return 0; // クリックイベント
    }
    int ret = flutter_nhgetch();
    if (ret == 0 && g_pending_poscmd) {
        g_pending_poscmd = 0;
        *x = (coordxy) g_pending_poscmd_x;
        *y = (coordxy) g_pending_poscmd_y;
        if (program_state.input_state == getposInp) {
            *event = FLUTTER_POSCMD_MENU;
        } else if (g_pending_poscmd_mod == FLUTTER_POSCMD_SMART_ADJACENT) {
            *event = resolve_smart_adjacent_mod(*x, *y);
        } else {
            *event = g_pending_poscmd_mod;
        }
        debuglog("flutter_nh_poskey: consumed PosCmd from nhgetch x=%d y=%d mod=%d (resolved=%d)",
                 g_pending_poscmd_x, g_pending_poscmd_y, g_pending_poscmd_mod, *event);
    }
    return ret;
}

static void flutter_nhbell(void) {
    debuglog("flutter_nhbell");
}

static boolean flutter_is_direction_prompt(const char* question) {
    if (!question || !*question) {
        return FALSE;
    }

    if (strstr(question, "what direction")
        || strstr(question, "What direction")
        || strstr(question, "which direction")
        || strstr(question, "Which direction")
        || strstr(question, "どの方向")
        || strstr(question, "どちらの方向")) {
        return TRUE;
    }

    return FALSE;
}

static char flutter_yn_function(const char* question, const char* choices, char def) {
    debuglog("flutter_yn_function: %s (%s) def=%c", question, choices, def);

    /* DartHack: 文字列推測に加え C コアの getdirInp 状態を直接判定 */
    if (program_state.input_state == getdirInp || flutter_is_direction_prompt(question)) {
        char message[BUFSZ];

        if (choices && *choices && !strchr(question, '[')) {
            char choicebuf[QBUFSZ];
            intptr_t esc;

            strncpy(choicebuf, choices, sizeof(choicebuf) - 1);
            choicebuf[sizeof(choicebuf) - 1] = '\0';

            esc = (intptr_t) strchr(choicebuf, '\033');
            if (esc) {
                choicebuf[esc - (intptr_t) choicebuf] = '\0';
            }

            Snprintf(message, sizeof message, "%s [%s]", question, choicebuf);
            if (def) {
                Snprintf(eos(message), BUFSZ - strlen(message), "(%c) ", def);
            }
        } else {
            Snprintf(message, sizeof message, "%s ", question);
        }

        flutter_clear_nhwindow(WIN_MESSAGE);
        flutter_putstr(WIN_MESSAGE, ATR_BOLD, message);
        return (char) flutter_nhgetch();
    }
    
    g_yn_result = 0;
    g_yn_done = 0;
    
    const char* effective_choices = choices;
    if ((!effective_choices || !*effective_choices) && question) {
        if (strstr(question, "[y|n]") || strstr(question, "[y/n]") ||
            strstr(question, "(y/n)") || strstr(question, "adjust?")) {
            effective_choices = "yn";
        }
    }
    
    if (g_yn_function_cb) {
        char* q_utf8 = convert_cp437_to_utf8(question);
        g_yn_function_cb(q_utf8 ? q_utf8 : question, effective_choices, (int)def);
    } else {
        return def;
    }
    
    while (!g_yn_done) {
        usleep(10000); // 10ms
    }
    
    char res = g_yn_result;
    if (res == '\033') {
        if (choices && strchr(choices, 'q'))
            res = 'q';
        else if (choices && strchr(choices, 'n'))
            res = 'n';
        else
            res = def;
    }
    return res;
}

static void flutter_getlin(const char* prompt, char* buf) {
    debuglog("flutter_getlin: %s", prompt);
    
    g_getline_result[0] = '\0';
    g_getline_done = 0;
    
    if (g_getline_cb) {
        char* p_utf8 = convert_cp437_to_utf8(prompt);
        g_getline_cb(p_utf8 ? p_utf8 : prompt, buf);
    } else {
        strcpy(buf, "a");
        return;
    }
    
    while (!g_getline_done) {
        usleep(10000); // 10ms
    }
    
    strcpy(buf, g_getline_result);
}

/* winX.c 準拠の DEC VT100 / curses 罫線文字 (0x80..0xFF) から Unicode への変換テーブル */
static const unsigned short decgraphics_to_unicode[128] = {
    0x0000, 0x0001, 0x0002, 0x0003, 0x0004, 0x0005, 0x0006, 0x0007,
    0x0008, 0x0009, 0x000A, 0x000B, 0x000C, 0x000D, 0x000E, 0x000F,
    0x0010, 0x0011, 0x0012, 0x0013, 0x0014, 0x0015, 0x0016, 0x0017,
    0x0018, 0x0019, 0x001A, 0x001B, 0x001C, 0x001D, 0x001E, 0x001F,
    0x0020, 0x0021, 0x0022, 0x0023, 0x0024, 0x0025, 0x0026, 0x0027,
    0x0028, 0x0029, 0x002A, 0x002B, 0x002C, 0x002D, 0x002E, 0x002F,
    0x0030, 0x0031, 0x0032, 0x0033, 0x0034, 0x0035, 0x0036, 0x0037,
    0x0038, 0x0039, 0x003A, 0x003B, 0x003C, 0x003D, 0x003E, 0x003F,
    0x0040, 0x0041, 0x0042, 0x0043, 0x0044, 0x0045, 0x0046, 0x0047,
    0x0048, 0x0049, 0x004A, 0x004B, 0x004C, 0x004D, 0x004E, 0x004F,
    0x0050, 0x0051, 0x0052, 0x0053, 0x0054, 0x0055, 0x0056, 0x0057,
    0x0058, 0x0059, 0x005A, 0x005B, 0x005C, 0x005D, 0x005E, 0x005F,
    0x2666, 0x2592, 0x0062, 0x0063, 0x0064, 0x0065, 0x00B0, 0x00B1,
    0x2591, 0x00A4, 0x2518, 0x2510, 0x250C, 0x2514, 0x253C, 0x23BA,
    0x23BB, 0x2500, 0x23BC, 0x23BD, 0x251C, 0x2524, 0x2534, 0x252C,
    0x2502, 0x2264, 0x2265, 0x03C0, 0x2260, 0x00A3, 0x00B7, 0x007F
};

/* glyph_info からタイルID・Unicode文字・ARGB色を一括解決する共通ヘルパー */
static void resolve_glyph_visual(const glyph_info *glyphinfo, int *out_tile, int *out_ch, int *out_color) {
    if (!glyphinfo) {
        *out_tile = -1;
        *out_ch = ' ';
        *out_color = 0;
        return;
    }
    *out_tile = glyphinfo->gm.tileidx;

    int color;
    if (glyphinfo->gm.customcolor != 0) {
        uint32 custom = glyphinfo->gm.customcolor;
        if ((custom & NH_BASIC_COLOR) != 0) {
            color = nhcolor_to_RGB(COLORVAL(custom));
        } else {
            /* 24-bit RGB (RRGGBB) */
            color = (int) (COLORVAL(custom) | 0xFF000000);
        }
    } else {
        color = nhcolor_to_RGB(glyphinfo->gm.sym.color);
    }
    *out_color = color;

    int ch = glyphinfo->ttychar;
#ifdef ENHANCED_SYMBOLS
    struct unicode_representation *u_rep = glyphinfo->gm.u;
    if (!u_rep && SYMHANDLING(H_UTF8) && glyphinfo->glyph >= 0 && glyphinfo->glyph < MAX_GLYPH) {
        u_rep = glyphmap[glyphinfo->glyph].u;
    }
    if (SYMHANDLING(H_UTF8) && u_rep && u_rep->utf8str) {
        ch = (int) u_rep->utf32ch;
    } else
#endif
    if ((SYMHANDLING(H_DEC) || SYMHANDLING(H_CURS)) && (ch & 0x80) != 0) {
        ch = (int) decgraphics_to_unicode[ch & 0x7F];
    } else if (ch >= 0 && ch < 256) {
        ch = cp437_to_unicode[ch];
    }
    *out_ch = ch;
}

static void flutter_print_glyph(winid wid, coordxy x, coordxy y, const glyph_info* glyphinfo, const glyph_info* bkglyphinfo) {
    (void)bkglyphinfo;
    int tile = -1;
    int ch = ' ';
    int color = 0;
    unsigned int special = glyphinfo->gm.glyphflags;
    int bktile = -1;
    int bkchar = ' ';
    int bkcolor = 0;

    /* defaults.nh および #options の hilite_pet / hilite_pile 設定に連動 */
    if (!iflags.hilite_pet) {
        special &= ~(MG_PET | MG_RIDDEN);
    }
    if (!iflags.hilite_pile) {
        special &= ~MG_OBJPILE;
    }

    resolve_glyph_visual(glyphinfo, &tile, &ch, &color);

    /* 
     * back_to_glyph(x, y) による純粋な背景地形タイル・背景文字の算出
     * 飲み込まれ中、未探索グリフ（MG_UNEXPL）、または視界外かつ未視認・未記憶マス
     * （警告・テレパシー・アイテム/罠探知等を含む）では bktile = -1 として暗闇を維持し、
     * 地形ネタバレおよび不自然な背景透過を防止する。
     */
    if (isok(x, y) && !u.uswallow) {
        boolean is_unexplored = (glyphinfo->gm.glyphflags & MG_UNEXPL) != 0;
        boolean is_unseen_tile = !cansee(x, y)
            && (levl[x][y].seenv == 0 || glyph_is_unexplored(levl[x][y].glyph));

        if (!is_unexplored && !is_unseen_tile) {
            int bkglyph = back_to_glyph(x, y);
            if (bkglyph != NO_GLYPH && bkglyph != GLYPH_UNEXPLORED) {
                glyph_info bk_gi;
                int tmp_bk_tile = -1;
                map_glyphinfo(x, y, bkglyph, 0, &bk_gi);
                resolve_glyph_visual(&bk_gi, &tmp_bk_tile, &bkchar, &bkcolor);
                bktile = tmp_bk_tile;
            }
        }
    }

    if (g_print_glyph_cb) {
        g_print_glyph_cb((int)wid, (int)x, (int)y, tile, ch, color, (int)special, bktile, bkchar, bkcolor);
    }
}

/* ----------------------------------------------------
 * アニメーション通知フック実装 (視界フィルタ & ラン抑止付き)
 * ---------------------------------------------------- */
int flutter_anim_is_enabled(void) {
    return (g_anim_enabled && g_anim_event_cb != NULL) ? 1 : 0;
}

void flutter_anim_move(int entity_kind, unsigned int entity_id,
                       int from_x, int from_y, int to_x, int to_y) {
    if (entity_kind == 1) {
        if (from_x < 0 && from_y < 0) {
            /* 階層切替・初回配置: 座標同期のみ行いアニメーションは発火しない */
            g_last_hero_x = to_x;
            g_last_hero_y = to_y;
            return;
        }
        int prev_x = g_last_hero_x;
        int prev_y = g_last_hero_y;
        g_last_hero_x = to_x;
        g_last_hero_y = to_y;
        if (prev_x < 0 || prev_y < 0) {
            if (isok(from_x, from_y) && (from_x != to_x || from_y != to_y)) {
                prev_x = from_x;
                prev_y = from_y;
            } else {
                return;
            }
        } else if (prev_x == to_x && prev_y == to_y) {
            return;
        }
        from_x = prev_x;
        from_y = prev_y;
    }

    if (!g_anim_enabled || !g_anim_event_cb) return;
    if (svc.context.run > 0 || svc.context.travel || gm.multi > 0) return;
    if (!isok(from_x, from_y) || !isok(to_x, to_y)) return;

    /* チェビシェフ距離 3 以上（テレポート等の大移動）は即時ワープ */
    int dx = to_x - from_x;
    int dy = to_y - from_y;
    if (dx < 0) dx = -dx;
    if (dy < 0) dy = -dy;
    if (dx > 2 || dy > 2) return;

    int tile = -1;
    int ch = (entity_kind == 1) ? '@' : ' ';
    int color = 0;

    if (entity_kind == 1) {
        int glyph = levl[from_x][from_y].glyph;
        if (glyph == NO_GLYPH || glyph == GLYPH_UNEXPLORED) {
            glyph = monnum_to_glyph(u.umonnum, flags.female ? FEMALE : MALE);
        }
        glyph_info gi;
        map_glyphinfo(to_x, to_y, glyph, 0, &gi);
        resolve_glyph_visual(&gi, &tile, &ch, &color);
    } else if (entity_kind == 2) {
        struct monst *mtmp = m_at(to_x, to_y);
        if (!mtmp || mtmp->m_id != entity_id || mtmp->mundetected || !canseemon(mtmp)) {
            return;
        }
        if (!cansee(from_x, from_y) && !cansee(to_x, to_y)) {
            return;
        }
        int glyph = glyph_is_monster(levl[from_x][from_y].glyph)
            ? levl[from_x][from_y].glyph
            : mon_to_glyph(mtmp, newsym_rn2);
        glyph_info gi;
        map_glyphinfo(to_x, to_y, glyph, 0, &gi);
        resolve_glyph_visual(&gi, &tile, &ch, &color);
    }

    g_anim_event_cb((int32_t)g_anim_turn_id, 1, (int32_t)entity_id,
                    (int32_t)from_x, (int32_t)from_y, (int32_t)to_x, (int32_t)to_y,
                    (int32_t)tile, (int32_t)ch, (int32_t)color);
}

void flutter_anim_attack(int attacker_kind, unsigned int attacker_id,
                         int from_x, int from_y, int to_x, int to_y, int hit) {
    if (!g_anim_enabled || !g_anim_event_cb) return;
    if (!isok(from_x, from_y) || !isok(to_x, to_y)) return;
    if (from_x == to_x && from_y == to_y) return;

    /* 主人公が関与しない戦闘は視界内のみ通知 */
    int hero_involved = (attacker_kind == 1) || (to_x == (int)u.ux && to_y == (int)u.uy);
    if (!hero_involved && !cansee(from_x, from_y) && !cansee(to_x, to_y)) {
        return;
    }
    if (attacker_kind == 2) {
        struct monst *magr = m_at(from_x, from_y);
        if (magr && magr->m_id == attacker_id && (!canseemon(magr) || magr->mundetected)) {
            if (!hero_involved) return;
        }
    }

    g_anim_event_cb((int32_t)g_anim_turn_id, 2, (int32_t)attacker_id,
                    (int32_t)from_x, (int32_t)from_y, (int32_t)to_x, (int32_t)to_y,
                    hit ? 1 : 0, (int32_t)attacker_kind, 0);
}

void flutter_anim_death(unsigned int entity_id, int x, int y, int glyph) {
    if (!g_anim_enabled || !g_anim_event_cb) return;
    if (!isok(x, y) || !cansee(x, y)) return;

    struct monst *m = m_at(x, y);
    if (m && m->m_id == entity_id && (m->mundetected || !canseemon(m))) {
        return;
    }

    /* 幻覚中など画面上に見えている表示グリフと食い違わないよう、見えているグリフを優先 */
    int use_glyph = glyph;
    if (glyph_is_monster(levl[x][y].glyph)) {
        use_glyph = levl[x][y].glyph;
    }

    glyph_info gi;
    int tile = -1, ch = ' ', color = 0;
    map_glyphinfo(x, y, use_glyph, 0, &gi);
    resolve_glyph_visual(&gi, &tile, &ch, &color);

    g_anim_event_cb((int32_t)g_anim_turn_id, 3, (int32_t)entity_id,
                    (int32_t)x, (int32_t)y, (int32_t)x, (int32_t)y,
                    (int32_t)tile, (int32_t)ch, (int32_t)color);
}

void flutter_anim_projectile_seed(int start_x, int start_y, int glyph) {
    (void)glyph;
    if (!g_anim_enabled || !g_anim_event_cb) {
        g_proj_has_seed = 0;
        return;
    }
    if (isok(start_x, start_y)) {
        g_proj_has_seed = 1;
        g_proj_seed_x = start_x;
        g_proj_seed_y = start_y;
    } else {
        g_proj_has_seed = 0;
    }
}

int flutter_anim_projectile(int style, int from_x, int from_y,
                            int to_x, int to_y, int glyph) {
    if (from_x == -1 && from_y == -1) {
        /* 飛び道具・光線シーケンス開始 */
        g_projectile_anim_active++;
        g_proj_has_seed = 0;
        return (g_anim_enabled && g_anim_event_cb) ? 1 : 0;
    }
    if (from_x == -2 && from_y == -2) {
        /* 飛び道具・光線シーケンス終了 */
        if (g_projectile_anim_active > 0) {
            g_projectile_anim_active--;
        }
        g_proj_has_seed = 0;
        return (g_anim_enabled && g_anim_event_cb) ? 1 : 0;
    }

    if (!g_anim_enabled || !g_anim_event_cb) {
        return 0;
    }

    if (!isok(to_x, to_y)) {
        return 1;
    }

    int fx = isok(from_x, from_y) ? from_x : to_x;
    int fy = isok(from_x, from_y) ? from_y : to_y;
    if (g_proj_has_seed) {
        if (fx == to_x && fy == to_y && isok(g_proj_seed_x, g_proj_seed_y)) {
            fx = g_proj_seed_x;
            fy = g_proj_seed_y;
        }
        g_proj_has_seed = 0;
    }

    boolean can_see_to = cansee(to_x, to_y);
    boolean can_see_from = isok(fx, fy) && cansee(fx, fy);
    if (!can_see_to && !can_see_from) {
        return 1; /* 視界外: 通知せず C 側一時描画も抑止 */
    }

    glyph_info gi;
    int tile = -1, ch = '*', color = 0;
    map_glyphinfo(to_x, to_y, glyph, 0, &gi);
    resolve_glyph_visual(&gi, &tile, &ch, &color);

    (void)style;
    g_anim_event_cb((int32_t)g_anim_turn_id, 4, 0,
                    (int32_t)fx, (int32_t)fy, (int32_t)to_x, (int32_t)to_y,
                    (int32_t)tile, (int32_t)ch, (int32_t)color);
    return 1;
}

static int resolve_explosion_argb(int expltype) {
    if (Hallucination) {
        return nhcolor_to_RGB(rn2(CLR_MAX));
    }
    switch (expltype) {
        case EXPL_FIERY:   return 0xFFFF6D00;
        case EXPL_FROSTY:  return 0xFF80D8FF;
        case EXPL_MAGICAL: return 0xFFCE93D8;
        case EXPL_NOXIOUS: return 0xFF69F0AE;
        case EXPL_WET:     return 0xFF42A5F5;
        case EXPL_MUDDY:   return 0xFFBA7C59;
        case EXPL_DARK:    return 0xFF7E57C2;
        default:           return 0xFFFFA726;
    }
}

void flutter_anim_obj_move(int obj_kind, int from_x, int from_y,
                           int to_x, int to_y, int glyph) {
    if (!g_anim_enabled || !g_anim_event_cb) return;
    if (svc.context.run > 0 || svc.context.travel || gm.multi > 0) return;
    if (!isok(from_x, from_y) || !isok(to_x, to_y)) return;
    if (from_x == to_x && from_y == to_y) return;
    if (Blind || (!cansee(from_x, from_y) && !cansee(to_x, to_y))) return;

    glyph_info gi;
    int tile = -1, ch = '`', color = 0;
    map_glyphinfo(to_x, to_y, glyph, 0, &gi);
    resolve_glyph_visual(&gi, &tile, &ch, &color);

    g_anim_event_cb((int32_t)g_anim_turn_id, 5, (int32_t)obj_kind,
                    (int32_t)from_x, (int32_t)from_y, (int32_t)to_x, (int32_t)to_y,
                    (int32_t)tile, (int32_t)ch, (int32_t)color);
}

void flutter_anim_vfx(int vfx_kind, int from_x, int from_y,
                      int to_x, int to_y, int color_or_elem, int intensity) {
    if (!g_anim_enabled || !g_anim_event_cb) return;
    if (!isok(to_x, to_y)) return;
    if (!isok(from_x, from_y)) {
        from_x = to_x;
        from_y = to_y;
    }

    /* 盲目中は自己感覚系(レベルアップ・大被ダメシェイク)以外の視覚VFXを抑止 */
    int is_self_nonvisual = (vfx_kind == 7 /* LEVEL_UP */ || vfx_kind == 10 /* BIG_HIT_SHAKE */);
    if (Blind && !is_self_nonvisual) return;

    /* 爆発は呼び出し側で3x3視界判定済み。それ以外は視界チェック */
    if (vfx_kind != 5 /* EXPLOSION */ && !is_self_nonvisual) {
        if (!cansee(from_x, from_y) && !cansee(to_x, to_y)) return;
    }

    int argb = 0;
    if (vfx_kind == 4 /* POTION_SPLASH */) {
        argb = Hallucination ? nhcolor_to_RGB(rn2(CLR_MAX)) : nhcolor_to_RGB(color_or_elem);
    } else if (vfx_kind == 5 /* EXPLOSION */) {
        argb = resolve_explosion_argb(color_or_elem);
    } else if (vfx_kind == 8 /* SUMMON */) {
        if (Hallucination) {
            argb = nhcolor_to_RGB(rn2(CLR_MAX));
        } else {
            /* 非幻覚時は param1=0 (Dart側 tuning 色を使用) とし、param2 に召喚種別(0:通常, 1:悪魔, 2:天使)を渡す */
            argb = 0;
            intensity = color_or_elem;
        }
    } else {
        argb = color_or_elem;
    }

    g_anim_event_cb((int32_t)g_anim_turn_id, 6, (int32_t)vfx_kind,
                    (int32_t)from_x, (int32_t)from_y, (int32_t)to_x, (int32_t)to_y,
                    (int32_t)argb, (int32_t)intensity, 0);
}

void flutter_anim_float_text(int text_kind, int x, int y,
                             int value, int color_or_elem) {
    if (!g_anim_event_cb || !isok(x, y)) return;

    /* 主人公の大被ダメ（最大HPの20%以上）時はアニメーションONなら控えめシェイクも同時発火 */
    if (text_kind == 1 /* DMG_HERO */ && value > 0 && g_anim_enabled) {
        int max_hp = Upolyd ? u.mhmax : u.uhpmax;
        if (max_hp > 0 && value * 5 >= max_hp) {
            flutter_anim_vfx(10 /* BIG_HIT_SHAKE */, x, y, x, y, 0, 2);
        }
    }

    if (!g_floating_text_enabled) return;

    /* ラン・トラベル中は主人公被ダメ以外のテキスト過剰発火を抑止 */
    if (text_kind != 1 && (svc.context.run > 0 || svc.context.travel)) return;

    g_anim_event_cb((int32_t)g_anim_turn_id, 7, (int32_t)text_kind,
                    (int32_t)x, (int32_t)y, (int32_t)x, (int32_t)y,
                    (int32_t)value, (int32_t)color_or_elem, 0);
}

void flutter_anim_mon_damage(struct monst *mon, int dmg) {
    if (!g_floating_text_enabled || !g_anim_event_cb || !mon || dmg <= 0) return;

    int tx = (int) mon->mx;
    int ty = (int) mon->my;
    /* ロングワームの胴体・尻尾被弾時は実際の被弾セグメント座標を使用 */
    if (mon->wormno && gn.notonhead && isok(gb.bhitpos.x, gb.bhitpos.y)) {
        tx = (int) gb.bhitpos.x;
        ty = (int) gb.bhitpos.y;
    }
    if (!isok(tx, ty)) return;

    /* オブジェクト・家具擬態中の未露見ミミック保護（主人公ターンの視界内直接攻撃のみ許可） */
    int is_disguised_mimic =
        (M_AP_TYPE(mon) == M_AP_OBJECT || M_AP_TYPE(mon) == M_AP_FURNITURE)
        && !glyph_is_monster(levl[tx][ty].glyph);
    if (is_disguised_mimic) {
        if (svc.context.mon_moving || !cansee(tx, ty)) {
            return;
        }
    }

    /* 視界内・赤外線・テレパシー・感知・警告・組み合い・視界内'I'または主人公直接命中の検知可能判定 */
    int perceivable =
        canspotmon(mon)
        || mon_warning(mon)
        || (mon == u.ustuck)
        || (cansee(tx, ty) && (glyph_is_invisible(levl[tx][ty].glyph) || !svc.context.mon_moving));
    if (!perceivable) return;

    flutter_anim_float_text(2 /* DMG_MON */, tx, ty, dmg, 0);
}

/* 主人公の30種状態マスク（実在マクロのみ使用）を算出 */
static uint32_t compute_hero_status_mask(void) {
    uint32_t m = 0;
    if (Stoned)                                                       m |= (1u << 0);  /* 石化 */
    if (Slimed)                                                       m |= (1u << 1);  /* 粘液化 */
    if (Strangled)                                                    m |= (1u << 2);  /* 窒息 */
    if (Sick && (u.usick_type & SICK_VOMITABLE))                      m |= (1u << 3);  /* 食中毒 */
    if (Sick && (u.usick_type & SICK_NONVOMITABLE))                   m |= (1u << 4);  /* 病気 */
    if (u.ustuck && !u.uswallow
        && !(Upolyd && sticks(gy.youmonst.data))
        && u.ustuck->data->mlet == S_EEL)                             m |= (1u << 5);  /* 捕縛(溺水危機) */
    if (u.utrap && u.utraptype == TT_LAVA)                            m |= (1u << 6);  /* 溶岩 */
    if (Blind)                                                        m |= (1u << 7);  /* 盲目 */
    if (Deaf)                                                         m |= (1u << 8);  /* 難聴 */
    if (Confusion)                                                    m |= (1u << 9);  /* 混乱 */
    if (Stunned)                                                      m |= (1u << 10); /* 朦朧 */
    if (Hallucination)                                                m |= (1u << 11); /* 幻覚 */
    if (gm.multi < 0 && gm.multi_reason
        && (!strncmp(gm.multi_reason, "paralyzed", 9)
            || !strncmp(gm.multi_reason, "frozen", 6)))               m |= (1u << 12); /* 麻痺 */
    if (u.usleep || (gm.multi < 0 && gm.multi_reason
        && !strncmp(gm.multi_reason, "sleeping", 8)))                 m |= (1u << 13); /* 睡眠 */
    if (gm.multi < 0 && !u.usleep && unconscious())                   m |= (1u << 14); /* 失神 */
    if (u.ustuck && u.uswallow)                                       m |= (1u << 15); /* 丸呑み */
    if (u.ustuck && !u.uswallow
        && !(Upolyd && sticks(gy.youmonst.data))
        && u.ustuck->data->mlet != S_EEL)                             m |= (1u << 16); /* 拘束 */
    if (u.utrap && u.utraptype != TT_LAVA
        && u.utraptype != TT_BURIEDBALL)                              m |= (1u << 17); /* 罠拘束 */
    if (Punished || (u.utrap && u.utraptype == TT_BURIEDBALL))        m |= (1u << 18); /* 懲罰 */
    if (Glib)                                                         m |= (1u << 19); /* 滑手 */
    if (Wounded_legs)                                                 m |= (1u << 20); /* 脚傷 */
    if (Underwater)                                                   m |= (1u << 21); /* 水没 */
    if (condtests[bl_elf_iron].test)                                  m |= (1u << 22); /* 鉄過敏 */
    if (Levitation)                                                   m |= (1u << 23); /* 浮遊 */
    if (Flying)                                                       m |= (1u << 24); /* 飛行 */
    if (u.usteed != 0)                                                m |= (1u << 25); /* 騎乗 */
    if (u.umconf != 0)                                                m |= (1u << 26); /* 発光(混乱の手) */
    if (Fast)                                                         m |= (1u << 27); /* 加速 */
    if (Invis)                                                        m |= (1u << 28); /* 透明 */
    if (u.ustuck && !u.uswallow
        && Upolyd && sticks(gy.youmonst.data))                        m |= (1u << 29); /* 保持 */
    return m;
}

/* モンスターのネタバレなし9状態マスク（m->mcan除外・!mcanmove・mblinded>0）を算出 */
static uint16_t compute_mon_status_mask(const struct monst *mon) {
    uint16_t m = 0;
    if (mon->msleeping)           m |= (1u << 0); /* 睡眠 */
    if (!mon->mcanmove)           m |= (1u << 1); /* 麻痺（防具着脱中のmfrozenは除外） */
    if (mon->mconf)               m |= (1u << 2); /* 混乱 */
    if (mon->mstun)               m |= (1u << 3); /* 朦朧 */
    if (mon->mblinded > 0)        m |= (1u << 4); /* 後天的盲目（生来目なし除外） */
    if (mon->mflee)               m |= (1u << 5); /* 逃走 */
    if (mon->mtrapped)            m |= (1u << 6); /* 罠拘束 */
    if (mon->mspeed == MSLOW)     m |= (1u << 7); /* 減速 */
    if (mon->mspeed == MFAST)     m |= (1u << 8); /* 加速 */
    return m;
}

static void reset_status_trackers(int send_clear_event) {
    g_status_baseline_ready = 0;
    g_prev_hero_status_mask = 0;
    g_prev_hero_hunger = NOT_HUNGRY;
    g_prev_hero_cap = UNENCUMBERED;
    g_mon_status_track_count = 0;
    memset(g_prev_ambient_status, 0, sizeof(g_prev_ambient_status));
    if (send_clear_event && g_anim_event_cb) {
        g_anim_event_cb((int32_t)g_anim_turn_id, 8, 0, -1, -1, 0, 0, 0, 0, 0);
    }
}

static void sync_statuses_at_turn_boundary(void) {
    if (!g_anim_event_cb) return;

    /* 1. 主人公の状態変化評価（floatingText OFF中もベースライン常時更新） */
    uint32_t cur_hero_mask = compute_hero_status_mask();
    int cur_hunger = (int) u.uhs;
    int cur_cap = near_capacity();

    if (g_status_baseline_ready && isok(u.ux, u.uy)) {
        static const int hero_bit_to_code[30] = {
            1, 2, 3, 4, 5, 6, 7,
            10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25,
            50, 51, 52, 53, 54, 55, 56
        };
        uint32_t gained = cur_hero_mask & ~g_prev_hero_status_mask;
        if (gained && g_floating_text_enabled) {
            for (int b = 0; b < 30; b++) {
                if (gained & (1u << b)) {
                    flutter_anim_float_text(7 /* STATUS_GAIN */, (int) u.ux, (int) u.uy,
                                            hero_bit_to_code[b], 0);
                }
            }
        }
        /* 空腹段階（満腹への遷移 または 空腹悪化時のみ） */
        if (g_floating_text_enabled) {
            if (cur_hunger == SATIATED && g_prev_hero_hunger != SATIATED) {
                flutter_anim_float_text(7, (int) u.ux, (int) u.uy, 30, 0);
            } else if (cur_hunger > g_prev_hero_hunger && cur_hunger >= HUNGRY && cur_hunger <= STARVED) {
                flutter_anim_float_text(7, (int) u.ux, (int) u.uy, 30 + (cur_hunger - 1), 0);
            }
            /* 荷重段階（悪化時のみ） */
            if (cur_cap > g_prev_hero_cap && cur_cap >= SLT_ENCUMBER && cur_cap <= OVERLOADED) {
                flutter_anim_float_text(7, (int) u.ux, (int) u.uy, 40 + (cur_cap - 1), 0);
            }
        }
    }
    g_prev_hero_status_mask = cur_hero_mask;
    g_prev_hero_hunger = cur_hunger;
    g_prev_hero_cap = cur_cap;

    /* 2. モンスターの状態付与評価（512スロット追跡、未露見ミミック・新規出現誤爆を防止） */
    g_mon_status_gen++;
    static const int mon_bit_to_code[9] = { 16, 15, 12, 13, 10, 60, 20, 61, 54 };
    for (struct monst *mtmp = fmon; mtmp; mtmp = mtmp->nmon) {
        if (DEADMONSTER(mtmp) || !isok(mtmp->mx, mtmp->my)) continue;
        uint16_t cur_m = compute_mon_status_mask(mtmp);
        int found = -1;
        for (int i = 0; i < g_mon_status_track_count; i++) {
            if (g_mon_status_tracks[i].m_id == mtmp->m_id) {
                found = i;
                break;
            }
        }
        if (found >= 0) {
            uint16_t gained_m = cur_m & ~g_mon_status_tracks[found].mask;
            g_mon_status_tracks[found].mask = cur_m;
            g_mon_status_tracks[found].seen_gen = g_mon_status_gen;
            if (g_status_baseline_ready && gained_m && g_floating_text_enabled) {
                int disguised_mimic =
                    (M_AP_TYPE(mtmp) == M_AP_OBJECT || M_AP_TYPE(mtmp) == M_AP_FURNITURE)
                    && !glyph_is_monster(levl[mtmp->mx][mtmp->my].glyph);
                if (!disguised_mimic && canseemon(mtmp) && !mtmp->mundetected && cansee(mtmp->mx, mtmp->my)) {
                    for (int b = 0; b < 9; b++) {
                        if (gained_m & (1u << b)) {
                            flutter_anim_float_text(7, (int) mtmp->mx, (int) mtmp->my,
                                                    mon_bit_to_code[b], 0);
                        }
                    }
                }
            }
        } else if (g_mon_status_track_count < FLUTTER_MAX_TRACKED_MONS) {
            g_mon_status_tracks[g_mon_status_track_count].m_id = mtmp->m_id;
            g_mon_status_tracks[g_mon_status_track_count].mask = cur_m;
            g_mon_status_tracks[g_mon_status_track_count].seen_gen = g_mon_status_gen;
            g_mon_status_track_count++;
        }
    }
    /* 死亡・離脱したモンスターのエントリを圧縮解放 */
    int write_idx = 0;
    for (int i = 0; i < g_mon_status_track_count; i++) {
        if (g_mon_status_tracks[i].seen_gen == g_mon_status_gen) {
            if (write_idx != i) g_mon_status_tracks[write_idx] = g_mon_status_tracks[i];
            write_idx++;
        }
    }
    g_mon_status_track_count = write_idx;

    /* 3. 持続状態マイクロ演出（5カテゴリ・11ビット）の差分スキャン送信 */
    uint16_t cur_amb[COLNO][ROWNO];
    memset(cur_amb, 0, sizeof(cur_amb));

    if (isok(u.ux, u.uy)) {
        uint16_t ha = 0;
        if (cur_hero_mask & (1u << 13))                                       ha |= 0x0001; /* 睡眠 */
        if (cur_hero_mask & ((1u << 12) | (1u << 14)))                        ha |= 0x0002; /* 麻痺・失神 */
        if (cur_hero_mask & (1u << 9))                                        ha |= 0x0004; /* 混乱 */
        if (cur_hero_mask & (1u << 10))                                       ha |= 0x0008; /* 朦朧 */
        if (cur_hero_mask & ((1u << 23) | (1u << 24)))                        ha |= 0x0010; /* 浮遊・飛行 */
        if (cur_hero_mask & (1u << 0))                                        ha |= 0x0020; /* 石化 */
        if (cur_hero_mask & (1u << 1))                                        ha |= 0x0040; /* 粘液化 */
        if (cur_hero_mask & ((1u << 3) | (1u << 4)))                          ha |= 0x0080; /* 食中毒・病気 */
        if (cur_hero_mask & ((1u << 2) | (1u << 5) | (1u << 6)))              ha |= 0x0100; /* 窒息・溺水・溶岩 */
        if (cur_hero_mask & (1u << 26))                                       ha |= 0x0200; /* 混乱の手 */
        cur_amb[u.ux][u.uy] = ha;
    }

    if (!Blind) {
        for (struct monst *mtmp = fmon; mtmp; mtmp = mtmp->nmon) {
            if (DEADMONSTER(mtmp) || !isok(mtmp->mx, mtmp->my)) continue;
            if (mtmp->mx == u.ux && mtmp->my == u.uy) continue;
            int disguised_mimic =
                (M_AP_TYPE(mtmp) == M_AP_OBJECT || M_AP_TYPE(mtmp) == M_AP_FURNITURE)
                && !glyph_is_monster(levl[mtmp->mx][mtmp->my].glyph);
            if (disguised_mimic || mtmp->mundetected || !canseemon(mtmp) || !cansee(mtmp->mx, mtmp->my)) {
                continue;
            }
            uint16_t ma = 0;
            if (mtmp->msleeping)   ma |= 0x0001; /* 睡眠 */
            if (!mtmp->mcanmove)   ma |= 0x0002; /* 麻痺 */
            if (mtmp->mconf)       ma |= 0x0004; /* 混乱 */
            if (mtmp->mstun)       ma |= 0x0008; /* 朦朧 */
            if (mtmp->mflee)       ma |= 0x0400; /* 恐怖逃走 */
            cur_amb[mtmp->mx][mtmp->my] = ma;
        }
    }

    for (int x = 1; x < COLNO; x++) {
        for (int y = 0; y < ROWNO; y++) {
            if (cur_amb[x][y] != g_prev_ambient_status[x][y]) {
                g_prev_ambient_status[x][y] = cur_amb[x][y];
                g_anim_event_cb((int32_t)g_anim_turn_id, 8, (int32_t)cur_amb[x][y],
                                (int32_t)x, (int32_t)y, (int32_t)x, (int32_t)y, 0, 0, 0);
            }
        }
    }

    g_status_baseline_ready = 1;
}

// ----------------------------------------------------
// メニューウィンドウ用のハイジャック関数群
// ----------------------------------------------------

static int is_perminv_active_window(winid wid) {
    return (WIN_INVEN != WIN_ERR && wid == WIN_INVEN && iflags.perm_invent && !iflags.in_dumplog);
}

static int is_perminv_init_dummy(winid wid) {
    return (WIN_INVEN != WIN_ERR && wid == WIN_INVEN && !iflags.perm_invent && !program_state.in_moveloop);
}

static void perminv_work_append_raw(const char *s, size_t n) {
    if (!s || n == 0) return;
    if (g_perminv_work_len + n >= PERMINV_SNAP_SIZE - 1) {
        return;
    }
    memcpy(g_perminv_work + g_perminv_work_len, s, n);
    g_perminv_work_len += n;
    g_perminv_work[g_perminv_work_len] = '\0';
}

/* 共有リングバッファを使わずに CP437→UTF-8 変換して専用バッファへ追記する */
static void perminv_work_append_cp437(const char *str) {
    if (!str) return;
    const unsigned char *p = (const unsigned char *)str;
    while (*p && g_perminv_work_len < PERMINV_SNAP_SIZE - 8) {
        unsigned char c = *p;
        if (c == '\r' || c == '\n' || c == 0x1E || c == 0x1F) {
            g_perminv_work[g_perminv_work_len++] = ' ';
            p++;
            continue;
        }
        if (c < 0x80) {
            g_perminv_work[g_perminv_work_len++] = (char)c;
            p++;
            continue;
        }
        /* 有効な UTF-8 マルチバイト文字はそのままコピー */
        int utf8_len = 0;
        if ((c & 0xE0) == 0xC0 && p[1] && (p[1] & 0xC0) == 0x80) utf8_len = 2;
        else if ((c & 0xF0) == 0xE0 && p[1] && p[2] && (p[1] & 0xC0) == 0x80 && (p[2] & 0xC0) == 0x80) utf8_len = 3;
        else if ((c & 0xF8) == 0xF0 && p[1] && p[2] && p[3] && (p[1] & 0xC0) == 0x80 && (p[2] & 0xC0) == 0x80 && (p[3] & 0xC0) == 0x80) utf8_len = 4;
        if (utf8_len > 0) {
            memcpy(g_perminv_work + g_perminv_work_len, p, (size_t)utf8_len);
            g_perminv_work_len += (size_t)utf8_len;
            p += utf8_len;
            continue;
        }
        unsigned short uval = cp437_to_unicode[c];
        if (uval < 0x80) {
            g_perminv_work[g_perminv_work_len++] = (char)uval;
        } else if (uval < 0x800) {
            g_perminv_work[g_perminv_work_len++] = (char)(0xC0 | ((uval >> 6) & 0x1F));
            g_perminv_work[g_perminv_work_len++] = (char)(0x80 | (uval & 0x3F));
        } else {
            g_perminv_work[g_perminv_work_len++] = (char)(0xE0 | ((uval >> 12) & 0x0F));
            g_perminv_work[g_perminv_work_len++] = (char)(0x80 | ((uval >> 6) & 0x3F));
            g_perminv_work[g_perminv_work_len++] = (char)(0x80 | (uval & 0x3F));
        }
        p++;
    }
    g_perminv_work[g_perminv_work_len] = '\0';
}

static void flutter_start_menu(winid wid, unsigned long behavior) {
    debuglog("flutter_start_menu win=%d", wid);
    if (is_perminv_active_window(wid)) {
        g_perminv_work_len = 0;
        g_perminv_work[0] = '\0';
        return;
    }
    if (is_perminv_init_dummy(wid)) {
        return;
    }
    if (g_start_menu_cb) {
        g_start_menu_cb((int)wid);
    }
}

static void flutter_add_menu(winid wid, const glyph_info *glyphinfo, const anything *ident, char accelerator, char groupacc, int attr, int color, const char *str, unsigned int itemflags) {
    debuglog("flutter_add_menu win=%d, acc=%c, str=%s", wid, accelerator, str);
    int tile = (glyphinfo == &nul_glyphinfo) ? -1 : glyphinfo->gm.tileidx;

    if (is_perminv_active_window(wid)) {
        if (!str) return;
        intptr_t menu_ident = 0;
        if (ident) {
            memcpy(&menu_ident, ident, sizeof(void *));
            if ((sizeof(void *) == 8) && ((menu_ident & 0xFFFFFFFF00000000ULL) == 0) && (((int)ident->a_int) < 0)) {
                menu_ident = (intptr_t)(int)ident->a_int;
            }
        }
        char hdr[128];
        int n = snprintf(hdr, sizeof(hdr), "%lld\x1F%d\x1F%d\x1F%d\x1F%d\x1F%d\x1F",
                         (long long)menu_ident, (int)(unsigned char)accelerator,
                         (int)(unsigned char)groupacc, attr, color, tile);
        if (n > 0) {
            perminv_work_append_raw(hdr, (size_t)n);
            perminv_work_append_cp437(str);
            perminv_work_append_raw("\x1E", 1);
        }
        return;
    }
    if (is_perminv_init_dummy(wid)) {
        return;
    }
    
    if (g_add_menu_cb && str) {
        char* conv = convert_cp437_to_utf8(str);
        intptr_t menu_ident = 0;
        if (ident) {
            memcpy(&menu_ident, ident, sizeof(void *));
            if ((sizeof(void *) == 8) && ((menu_ident & 0xFFFFFFFF00000000ULL) == 0) && (((int)ident->a_int) < 0)) {
                menu_ident = (intptr_t)(int)ident->a_int;
            }
        }
        g_add_menu_cb(
            (int)wid,
            menu_ident,
            (int)accelerator,
            (int)groupacc,
            attr,
            conv ? conv : str,
            (itemflags & MENU_ITEMFLAGS_SELECTED) ? 1 : 0,
            color,
            tile
        );
    }
}

static void flutter_end_menu(winid wid, const char *prompt) {
    debuglog("flutter_end_menu win=%d, prompt=%s", wid, prompt ? prompt : "");
    if (is_perminv_active_window(wid)) {
        if (g_perm_invent_cb) {
            int idx = g_perminv_snap_idx;
            g_perminv_snap_idx = (g_perminv_snap_idx + 1) % PERMINV_SNAP_COUNT;
            memcpy(g_perminv_snaps[idx], g_perminv_work, g_perminv_work_len + 1);
            g_perm_invent_cb(PERMINV_EVT_SNAPSHOT, g_perminv_snaps[idx]);
        }
        return;
    }
    if (is_perminv_init_dummy(wid)) {
        return;
    }
    if (g_end_menu_cb) {
        char* conv = prompt ? convert_cp437_to_utf8(prompt) : NULL;
        g_end_menu_cb((int)wid, conv ? conv : (prompt ? prompt : ""));
    }
}

static int flutter_select_menu(winid wid, int how, menu_item **selected) {
    debuglog("flutter_select_menu win=%d, how=%d", wid, how);
    if (is_perminv_active_window(wid)) {
        if (selected) *selected = NULL;
        return 0;
    }
    
    g_selected_menu_item = -2; // 未選択状態
    g_selected_menu_count = -2;

    // Dart 側に入力モードを「メニュー選択モード」にするよう通知
    if (g_select_menu_cb) {
        g_select_menu_cb((int)wid, how);
    }

    // カウンタを上げてキー入力可能にする
    g_input_request_id++;
    if (g_dart_notify_input_cb) {
        g_dart_notify_input_cb(g_input_request_id, (int)program_state.input_state);
    }

    // ユーザーが選択を完了するかキャンセルするまで待機
    while (g_selected_menu_count == -2) {
        usleep(10000); // 10ms
    }

    if (g_selected_menu_count == -1) {
        *selected = NULL;
        return -1; // キャンセル / ABORT
    }

    if (g_selected_menu_count == 0) {
        *selected = NULL;
        return 0;
    }

    // 選択された項目を格納して返す
    *selected = (menu_item*)alloc(sizeof(menu_item) * g_selected_menu_count);
    for (int i = 0; i < g_selected_menu_count; ++i) {
        (*selected)[i].item = cg.zeroany;
        memcpy(&((*selected)[i].item), &g_selected_menu_items[i], sizeof(void *));
        (*selected)[i].count = g_selected_menu_counts[i];
    }

    return g_selected_menu_count;
}

static const char* flutter_complete_ext_cmd(const char* base) {
    int i, icmd = -1;
    int baselen;

    if (!base) return 0;
    baselen = (int) strlen(base);
    if (baselen == 0) return 0;

    for (i = 0; extcmdlist[i].ef_txt != (char *)0; i++) {
        if (!strncmpi(base, extcmdlist[i].ef_txt, baselen)) {
            if (icmd == -1) {
                icmd = i;
            } else {
                return 0;
            }
        }
    }

    if (icmd >= 0) {
        return extcmdlist[icmd].ef_txt;
    }
    return 0;
}

static void flutter_get_ext_cmd_auto(const char* query, char* bufp) {
    int n = 0, nl = 0;
    const char* complete = 0;
    int c;
    const int maxc = COLNO >= BUFSZ ? BUFSZ - 1 : COLNO;
    char display[BUFSZ];
    char prompt[BUFSZ];

    g_in_input_prompt = 1;

    Snprintf(prompt, sizeof(prompt), "%s ", query);
    flutter_putstr(WIN_MESSAGE, ATR_NONE, prompt);
    bufp[0] = 0;

    for (;;) {
        c = flutter_nhgetch();
        if (c == EOF || c == '\n') {
            bufp[n] = 0;
            if (complete) {
                strcpy(bufp, complete);
            }
            flutter_save_message(bufp);
            break;
        }
        if (c == '\033') {
            bufp[0] = (char) c;
            bufp[1] = 0;
            break;
        }
        if (c == 0x7f) {
            if (n > 0) {
                bufp[--n] = 0;
            }
        } else if ((unsigned char) c >= ' ' && n < maxc) {
            bufp[n] = (char) c;
            bufp[++n] = 0;
        }
        complete = flutter_complete_ext_cmd(bufp);
        if (complete) {
            Snprintf(display, sizeof(display), "%s%s", bufp, complete + n);
            flutter_putstr(WIN_MESSAGE, ATR_NONE, display);
        } else {
            flutter_putstr(WIN_MESSAGE, ATR_NONE, bufp);
        }
        nl = complete ? (int) strlen(complete) : n;
    }
    clear_nhwindow(WIN_MESSAGE);
    g_in_input_prompt = 0;
}

static int do_ext_cmd_text_flutter(void) {
    int i;
    char buf[BUFSZ];

    flutter_get_ext_cmd_auto("#", buf);

    (void) mungspaces(buf);
    if (buf[0] == 0 || buf[0] == '\033') {
        return -1;
    }

    if (!gi.in_doagain) {
        int j;
        for (j = 0; buf[j]; j++) {
            cmdq_add_key(CQ_REPEAT, buf[j]);
        }
        cmdq_add_key(CQ_REPEAT, '\n');
    }

    for (i = 0; extcmdlist[i].ef_txt != (char *)0; i++) {
        if (!strcmpi(buf, extcmdlist[i].ef_txt)) break;
    }

    if (extcmdlist[i].ef_txt == (char *)0) {
        char err[BUFSZ];
        Snprintf(err, sizeof(err), "%s: unknown extended command.", buf);
        flutter_putstr(WIN_MESSAGE, ATR_NONE, err);
        i = -1;
    }

    return i;
}

static int flutter_do_ext_cmd_menu(boolean complete) {
    winid wid;
    int i, count, what, flgs;
    menu_item *selected = NULL;
    anything any = cg.zeroany;
    char accelerator = 'a';
    const char *ptr;
    long show_all_ident = -1;

    wid = flutter_create_nhwindow(NHW_MENU);
    flutter_start_menu(wid, MENU_BEHAVE_STANDARD);

    for (i = 0; (ptr = extcmdlist[i].ef_txt); i++) {
        flgs = extcmdlist[i].flags;
        if ((flgs & (CMD_NOT_AVAILABLE | INTERNALCMD)) != 0)
            continue;
        if ((flgs & WIZMODECMD) && !wizard)
            continue;
        if (strcmp(ptr, "#") == 0 || strcmp(ptr, "?") == 0)
            continue;
        if (!complete && !(flgs & AUTOCOMPLETE) && !(flgs & WIZMODECMD))
            continue;

        any.a_long = (long) (i + 1);

        {
            char buf[BUFSZ];
            if (extcmdlist[i].ef_desc && *extcmdlist[i].ef_desc) {
                Sprintf(buf, "#%s\t%s", ptr, extcmdlist[i].ef_desc);
            } else {
                Sprintf(buf, "#%s", ptr);
            }
            flutter_add_menu(wid, &nul_glyphinfo, &any, accelerator, 0,
                             ATR_NONE, NO_COLOR, buf, MENU_ITEMFLAGS_NONE);
        }

        if (accelerator == 'z')
            accelerator = 'A';
        else if (accelerator == 'Z')
            accelerator = '!';
        else
            accelerator++;
    }

    if (!complete) {
        show_all_ident = (long) (i + 1);
        any.a_long = show_all_ident;
        flutter_add_menu(wid, &nul_glyphinfo, &any, '*', 0, ATR_NONE,
                         NO_COLOR, "(すべて表示)", MENU_ITEMFLAGS_NONE);
    }

    flutter_end_menu(wid, "拡張コマンド");
    count = flutter_select_menu(wid, PICK_ONE, &selected);
    what = count > 0 ? (int) selected[0].item.a_long - 1 : -1;
    if (selected)
        free((genericptr_t) selected);
    flutter_destroy_nhwindow(wid);

    if (!complete && what == (int) show_all_ident - 1)
        return flutter_do_ext_cmd_menu(TRUE);
    return what;
}

static int flutter_get_ext_cmd(void) {
    debuglog("flutter_get_ext_cmd: g_pending_extcmd_mode = %d, iflags.extmenu = %d",
             g_pending_extcmd_mode, iflags.extmenu);
    if (g_pending_extcmd_mode) {
        g_pending_extcmd_mode = 0;
        return do_ext_cmd_text_flutter();
    }
    if (iflags.extmenu) {
        return flutter_do_ext_cmd_menu(TRUE);
    }
    return do_ext_cmd_text_flutter();
}

static void flutter_get_nh_event(void) {}
static void flutter_mark_synch(void) {}
static char g_last_config_error_msg[4096] = {0};

void set_flutter_config_error_msg(const char* msg) {
    if (msg && *msg) {
        if (g_last_config_error_msg[0] != '\0') {
            size_t cur_len = strlen(g_last_config_error_msg);
            size_t max_len = sizeof(g_last_config_error_msg) - 1;
            if (cur_len + 1 < max_len) {
                strncat(g_last_config_error_msg, "\n", max_len - cur_len);
                cur_len++;
            }
            if (cur_len < max_len) {
                strncat(g_last_config_error_msg, msg, max_len - cur_len);
            }
        } else {
            strncpy(g_last_config_error_msg, msg, sizeof(g_last_config_error_msg) - 1);
            g_last_config_error_msg[sizeof(g_last_config_error_msg) - 1] = '\0';
        }
    }
}

static void flutter_wait_synch(void) {
    debuglog("flutter_wait_synch called! opt_initial=%d, msg='%s'", go.opt_initial, g_last_config_error_msg);
    if (g_last_config_error_msg[0] != '\0') {
        debuglog("CONFIG_ERROR_ALERT:%s", g_last_config_error_msg);
        g_last_config_error_msg[0] = '\0';
    }
    if (go.opt_initial) {
        debuglog("flutter_wait_synch: early init phase, returning to allow progress.");
    }
}
static void flutter_update_inventory(int status) {
    if (!iflags.perm_invent) {
        g_perminv_initial_synced = 0;
        if (g_perm_invent_cb) {
            g_perm_invent_cb(PERMINV_EVT_CLEAR, "");
        }
        return;
    }
    if (status != 0) {
        /* #perminv ('|') コマンドからのスクロールモード開始通知 */
        if (g_perm_invent_cb) {
            g_perm_invent_cb(PERMINV_EVT_ENTER_SCROLL, "");
        }
        return;
    }
    g_perminv_initial_synced = 1;
    repopulate_perminvent();
}
static win_request_info *flutter_ctrl_nhwindow(winid window UNUSED, int request UNUSED, win_request_info *wri UNUSED) {
    return (win_request_info *) 0;
}

extern void genl_putmixed(winid, int, const char *);
extern char genl_message_menu(char, int, const char *);
extern void genl_outrip(winid, int, time_t);
extern void genl_status_update(int, genericptr_t, int, int, int, unsigned long *);

// windowprocs を Flutter 用にセットアップする関数
static void HijackWindowProcs(void) {
    LOGD("HijackWindowProcs 1.1");

    flutter_procs.win_init_nhwindows = flutter_init_nhwindows;
    flutter_procs.win_player_selection = flutter_player_selection;
    flutter_procs.win_askname = flutter_askname;
    flutter_procs.win_get_nh_event = flutter_get_nh_event;
    flutter_procs.win_exit_nhwindows = flutter_exit_nhwindows;
    flutter_procs.win_suspend_nhwindows = flutter_suspend_nhwindows;
    flutter_procs.win_resume_nhwindows = flutter_resume_nhwindows;
    flutter_procs.win_create_nhwindow = flutter_create_nhwindow;
    flutter_procs.win_clear_nhwindow = flutter_clear_nhwindow;
    flutter_procs.win_display_nhwindow = flutter_display_nhwindow;
    flutter_procs.win_destroy_nhwindow = flutter_destroy_nhwindow;
    flutter_procs.win_curs = flutter_curs;
    flutter_procs.win_putstr = flutter_putstr;

    LOGD("HijackWindowProcs 1.2");

    flutter_procs.win_putmixed = genl_putmixed;
    flutter_procs.win_raw_print = flutter_raw_print;
    flutter_procs.win_raw_print_bold = flutter_raw_print_bold;
    flutter_procs.win_display_file = flutter_display_file;
    flutter_procs.win_nhgetch = flutter_nhgetch;
    flutter_procs.win_nh_poskey = flutter_nh_poskey;
    flutter_procs.win_nhbell = flutter_nhbell;
    flutter_procs.win_doprev_message = flutter_doprev_message;
    flutter_procs.win_yn_function = flutter_yn_function;
    flutter_procs.win_getlin = flutter_getlin;
    flutter_procs.win_get_ext_cmd = flutter_get_ext_cmd;
    flutter_procs.win_number_pad = flutter_number_pad;
    flutter_procs.win_delay_output = flutter_delay_output;
    flutter_procs.win_print_glyph = flutter_print_glyph;

    LOGD("HijackWindowProcs 1.3");

    // プレイヤー位置を Dart 側へ通知 (マップタップの #herecmdmenu 連動で使用)
    flutter_procs.win_cliparound = flutter_cliparound;

    // メニュー用の関数ポインタもセット！
    flutter_procs.win_start_menu = flutter_start_menu;
    flutter_procs.win_add_menu = flutter_add_menu;
    flutter_procs.win_end_menu = flutter_end_menu;
    flutter_procs.win_select_menu = flutter_select_menu;
    flutter_procs.win_message_menu = genl_message_menu;

    flutter_procs.win_mark_synch = flutter_mark_synch;
    flutter_procs.win_wait_synch = flutter_wait_synch;
    flutter_procs.win_outrip = genl_outrip;
    flutter_procs.win_preference_update = genl_preference_update;

    LOGD("HijackWindowProcs 1.4 (Status handlers)");

    // ステータス表示用のハンドラを Flutter 専用実装 (ハイライト対応) に設定
    flutter_procs.win_status_init = genl_status_init;
    flutter_procs.win_status_finish = genl_status_finish;
    flutter_procs.win_status_enablefield = flutter_status_enablefield;
    flutter_procs.win_status_update = flutter_status_update;
    flutter_procs.win_getmsghistory = flutter_getmsghistory;
    flutter_procs.win_putmsghistory = flutter_putmsghistory;

    flutter_procs.win_can_suspend = genl_can_suspend_no;
    flutter_procs.win_update_inventory = flutter_update_inventory;
    flutter_procs.win_ctrl_nhwindow = flutter_ctrl_nhwindow;

    flutter_procs.wincap |= WC_PERM_INVENT;
    flutter_procs.wincap2 |= (WC2_HILITE_STATUS | WC2_FLUSH_STATUS | WC2_HITPOINTBAR | WC2_STATUSLINES | WC2_EXTRASTATUS);

    and_procs = flutter_procs;
    and_procs.name = "and";
    tty_procs = flutter_procs;
    tty_procs.name = "tty";
    windowprocs = flutter_procs;
    iflags.windowtype_locked = TRUE;
    
    LOGD("flutter_procs setup completed! windowtype_locked set to TRUE.");
}

// NetHackステータスハイライト用 static 変数とハンドラ実装
#define MAXBLSTATS 30
static char flutter_status_vals[MAXBLSTATS][256];
static int flutter_status_colors[MAXBLSTATS];
static unsigned long *flutter_cond_hilites = NULL;
static int flutter_hp_percent = 100;
static int flutter_hp_color = CLR_WHITE;

extern void genl_status_init(void);
extern void genl_status_finish(void);
extern void genl_status_enablefield(int, const char *, const char *, boolean);

static void flutter_status_enablefield(int fieldidx, const char *nm, const char *fmt, boolean enable) {
    genl_status_enablefield(fieldidx, nm, fmt, enable);
    if (!enable && fieldidx >= 0 && fieldidx < MAXBLSTATS) {
        flutter_status_vals[fieldidx][0] = '\0';
        flutter_status_colors[fieldidx] = NO_COLOR;
    }
}

// バッファ上限を超えないように文字列を連結するヘルパー
static void append_str_bounded(char *dst, size_t dst_size, const char *src) {
    if (!dst || dst_size == 0 || !src || !*src) return;
    size_t cur_len = strlen(dst);
    if (cur_len >= dst_size - 1) return;
    size_t remain = dst_size - 1 - cur_len;
    strncat(dst, src, remain);
    dst[dst_size - 1] = '\0';
}

// コロン以降の値を先頭空白除去して抽出する（無ければ全体から先頭空白除去）
static void extract_after_colon_trimmed(const char *src, char *out, size_t out_size) {
    if (!out || out_size == 0) return;
    out[0] = '\0';
    if (!src || !*src) return;
    const char *colon = strchr(src, ':');
    const char *p = colon ? (colon + 1) : src;
    while (*p == ' ') p++;
    snprintf(out, out_size, "%s", p);
    size_t len = strlen(out);
    while (len > 0 && out[len - 1] == ' ') {
        out[--len] = '\0';
    }
}

// 括弧内の値を抽出する（例: "(16)" -> "16"）
static void extract_in_parens(const char *src, char *out, size_t out_size) {
    if (!out || out_size == 0) return;
    out[0] = '\0';
    if (!src || !*src) return;
    const char *open = strchr(src, '(');
    if (!open) return;
    open++;
    const char *close = strchr(open, ')');
    size_t len = close ? (size_t)(close - open) : strlen(open);
    if (len >= out_size) len = out_size - 1;
    memcpy(out, open, len);
    out[len] = '\0';
}

// 色指定付きテキストをステータス行へ安全に追記する（コンパクト表示用）
static void append_colored_segment(char *buf, size_t buf_size, int raw_color, const char *text, int *is_first) {
    if (!text || !*text) return;
    if (!*is_first) {
        append_str_bounded(buf, buf_size, " ");
    }
    int color = g_flutter_hilite_status_enabled ? (raw_color & 0xFF) : NO_COLOR;
    if (color == NO_COLOR || color == CLR_WHITE) {
        append_str_bounded(buf, buf_size, text);
    } else {
        char markup[512];
        snprintf(markup, sizeof(markup), "\\C%08X%s\\c", color, text);
        append_str_bounded(buf, buf_size, markup);
    }
    *is_first = 0;
}

static void append_status_field(char* buf, size_t buf_size, int idx, int* is_first) {
    if (idx == BL_CONDITION) {
        long active_conds = 0;
        sscanf(flutter_status_vals[idx], "%ld", &active_conds);
        
        for (int i = 0; i < CONDITION_COUNT; i++) {
            unsigned long mask = conditions[i].mask;
            if (active_conds & mask) {
                append_str_bounded(buf, buf_size, " ");
                int color = CLR_WHITE;
                if (g_flutter_hilite_status_enabled && flutter_cond_hilites) {
                    for (int c = 0; c < CLR_MAX; c++) {
                        if (flutter_cond_hilites[c] & mask) {
                            color = c;
                            break;
                        }
                    }
                }
                if (color == NO_COLOR || color == CLR_WHITE) {
                    append_str_bounded(buf, buf_size, conditions[i].text[1]);
                } else {
                    char markup[128];
                    snprintf(markup, sizeof(markup), "\\C%08X%s\\c", color, conditions[i].text[1]);
                    append_str_bounded(buf, buf_size, markup);
                }
            }
        }
    } else {
        if ((idx == BL_WEAPON && !flags.weaponstatus) ||
            (idx == BL_ARMOR && !flags.armorstatus) ||
            (idx == BL_TERRAIN && !flags.terrainstatus)) {
            return;
        }
        const char* val = flutter_status_vals[idx];
        if (!val || !*val) return;
        
        // 空白のみの文字列であれば出力をスキップ（平常時の空飢餓・空負荷等による末尾余白防止）
        const char* trimmed_check = val;
        while (*trimmed_check == ' ') {
            trimmed_check++;
        }
        if (!*trimmed_check) return;
        
        if (*is_first && *val == ' ') {
            val++;
        } else if (idx == BL_LEVELDESC && !*is_first) {
            append_str_bounded(buf, buf_size, " ");
        }
        
        while (*val == ' ') {
            append_str_bounded(buf, buf_size, " ");
            val++;
        }
        
        if (!*val) return;
        
        // hitpointbar 有効時の BL_TITLE（名前・職業）を HPバーマークアップとして出力
        if (idx == BL_TITLE && iflags.wc2_hitpointbar) {
            char markup[512];
            int hp_color = flutter_hp_color & 0xFF;
            int hp_pct = flutter_hp_percent;
            if (hp_pct < 0) hp_pct = 0;
            if (hp_pct > 100) hp_pct = 100;
            snprintf(markup, sizeof(markup), "\\B%08X,%03d:%s\\b", hp_color, hp_pct, val);
            append_str_bounded(buf, buf_size, markup);
            *is_first = 0;
            return;
        }
        
        int color = g_flutter_hilite_status_enabled ? (flutter_status_colors[idx] & 0xFF) : NO_COLOR;
        const int is_equip_link = (idx == BL_WEAPON || idx == BL_ARMOR);
        char segment[512];
        if (color == NO_COLOR || color == CLR_WHITE) {
            snprintf(segment, sizeof(segment), "%s", val);
        } else {
            snprintf(segment, sizeof(segment), "\\C%08X%s\\c", color, val);
        }
        if (is_equip_link) {
            char wrapped[600];
            snprintf(wrapped, sizeof(wrapped), "\\Lequipment:%s\\l", segment);
            append_str_bounded(buf, buf_size, wrapped);
        } else {
            append_str_bounded(buf, buf_size, segment);
        }
        *is_first = 0;
    }
}

// フィールド配列に従って1行分のステータス文字列を構築する共通ヘルパー
static void append_field_sequence(char *buf, size_t buf_size, const enum statusfields *fields) {
    int is_first = 1;
    for (int i = 0; fields[i] != BL_FLUSH; i++) {
        int idx = fields[i];
        if (idx == BL_HPMAX) {
            int color = flutter_status_colors[BL_HPMAX] & 0xFF;
            if (color == NO_COLOR) {
                flutter_status_colors[BL_HPMAX] = flutter_status_colors[BL_HP];
            }
        } else if (idx == BL_ENEMAX) {
            int color = flutter_status_colors[BL_ENEMAX] & 0xFF;
            if (color == NO_COLOR) {
                flutter_status_colors[BL_ENEMAX] = flutter_status_colors[BL_ENE];
            }
        }
        append_status_field(buf, buf_size, idx, &is_first);
    }
}

// 超コンパクト1行モード用の構築処理（階層・HP・Pw・AC・Xp/HD・空腹・負荷・状態異常のみ）
static void build_single_compact_status_line(char *line1, size_t line1_size) {
    int is_first = 1;

    // 1. 階層（階層:1 / Dlvl:1 -> Dlvl:1、特殊階名は末尾空白を除去してそのまま出力）
    const char *raw_lvl = flutter_status_vals[BL_LEVELDESC];
    if (raw_lvl && *raw_lvl) {
        while (*raw_lvl == ' ') raw_lvl++;
        char lvl_buf[128];
        const char *lvl_num = NULL;
        if (strncmp(raw_lvl, "階層:", strlen("階層:")) == 0) {
            lvl_num = raw_lvl + strlen("階層:");
        } else if (strncmp(raw_lvl, "Dlvl:", 5) == 0) {
            lvl_num = raw_lvl + 5;
        } else if (strncmp(raw_lvl, "迷宮:", strlen("迷宮:")) == 0) {
            lvl_num = raw_lvl + strlen("迷宮:");
        }
        if (lvl_num) {
            while (*lvl_num == ' ') lvl_num++;
            snprintf(lvl_buf, sizeof(lvl_buf), "Dlvl:%s", lvl_num);
        } else {
            snprintf(lvl_buf, sizeof(lvl_buf), "%s", raw_lvl);
        }
        size_t llen = strlen(lvl_buf);
        while (llen > 0 && lvl_buf[llen - 1] == ' ') {
            lvl_buf[--llen] = '\0';
        }
        append_colored_segment(line1, line1_size, flutter_status_colors[BL_LEVELDESC], lvl_buf, &is_first);
    }

    // 2. HP（hitpointbar ON 時は HP:cur/max 自体に HPバーを重ねる）
    {
        char hp_cur[64];
        char hp_max[64];
        extract_after_colon_trimmed(flutter_status_vals[BL_HP], hp_cur, sizeof(hp_cur));
        extract_in_parens(flutter_status_vals[BL_HPMAX], hp_max, sizeof(hp_max));
        if (*hp_cur) {
            char hp_txt[140];
            if (*hp_max) {
                snprintf(hp_txt, sizeof(hp_txt), "HP:%s/%s", hp_cur, hp_max);
            } else {
                snprintf(hp_txt, sizeof(hp_txt), "HP:%s", hp_cur);
            }
            if (iflags.wc2_hitpointbar) {
                int hp_color = flutter_hp_color & 0xFF;
                int hp_pct = flutter_hp_percent;
                if (hp_pct < 0) hp_pct = 0;
                if (hp_pct > 100) hp_pct = 100;
                if (!is_first) {
                    append_str_bounded(line1, line1_size, " ");
                }
                char markup[256];
                snprintf(markup, sizeof(markup), "\\B%08X,%03d:%s\\b", hp_color, hp_pct, hp_txt);
                append_str_bounded(line1, line1_size, markup);
                is_first = 0;
            } else {
                append_colored_segment(line1, line1_size, flutter_status_colors[BL_HP], hp_txt, &is_first);
            }
        }
    }

    // 3. Pw（魔力）
    {
        char ene_cur[64];
        char ene_max[64];
        extract_after_colon_trimmed(flutter_status_vals[BL_ENE], ene_cur, sizeof(ene_cur));
        extract_in_parens(flutter_status_vals[BL_ENEMAX], ene_max, sizeof(ene_max));
        if (*ene_cur) {
            char pw_txt[140];
            if (*ene_max) {
                snprintf(pw_txt, sizeof(pw_txt), "Pw:%s/%s", ene_cur, ene_max);
            } else {
                snprintf(pw_txt, sizeof(pw_txt), "Pw:%s", ene_cur);
            }
            int pw_color = flutter_status_colors[BL_ENE];
            if ((pw_color & 0xFF) == NO_COLOR) {
                pw_color = flutter_status_colors[BL_ENEMAX];
            }
            append_colored_segment(line1, line1_size, pw_color, pw_txt, &is_first);
        }
    }

    // 4. AC
    {
        char ac_val[64];
        extract_after_colon_trimmed(flutter_status_vals[BL_AC], ac_val, sizeof(ac_val));
        if (*ac_val) {
            char ac_txt[80];
            snprintf(ac_txt, sizeof(ac_txt), "AC:%s", ac_val);
            append_colored_segment(line1, line1_size, flutter_status_colors[BL_AC], ac_txt, &is_first);
        }
    }

    // 5. Xp / HD（経験値実数は省略）
    {
        char hd_val[64];
        char xp_val[64];
        extract_after_colon_trimmed(flutter_status_vals[BL_HD], hd_val, sizeof(hd_val));
        extract_after_colon_trimmed(flutter_status_vals[BL_XP], xp_val, sizeof(xp_val));
        if (*hd_val) {
            char hd_txt[80];
            snprintf(hd_txt, sizeof(hd_txt), "HD:%s", hd_val);
            append_colored_segment(line1, line1_size, flutter_status_colors[BL_HD], hd_txt, &is_first);
        } else if (*xp_val) {
            char xp_txt[80];
            snprintf(xp_txt, sizeof(xp_txt), "Xp:%s", xp_val);
            append_colored_segment(line1, line1_size, flutter_status_colors[BL_XP], xp_txt, &is_first);
        }
    }

    // 6. 空腹・負荷・状態異常（平常時空なら何も出力されない）
    append_status_field(line1, line1_size, BL_HUNGER, &is_first);
    append_status_field(line1, line1_size, BL_CAP, &is_first);
    append_status_field(line1, line1_size, BL_CONDITION, &is_first);
}

static void flutter_status_flush(void) {
    char line1[2048] = "";
    char line2[2048] = "";
    char line3[2048] = "";
    
    static const enum statusfields twoline_row1[] = {
        BL_TITLE, BL_STR, BL_DX, BL_CO, BL_IN, BL_WI, BL_CH, BL_ALIGN, BL_SCORE,
        BL_FLUSH
    };
    static const enum statusfields twoline_row2[] = {
        BL_LEVELDESC, BL_GOLD, BL_HP, BL_HPMAX, BL_ENE, BL_ENEMAX, BL_AC, BL_XP,
        BL_EXP, BL_HD, BL_TIME, BL_HUNGER, BL_CAP, BL_CONDITION,
        BL_WEAPON, BL_ARMOR, BL_TERRAIN, BL_VERS, BL_FLUSH
    };

    static const enum statusfields threeline_row1[] = {
        BL_TITLE, BL_STR, BL_DX, BL_CO, BL_IN, BL_WI, BL_CH, BL_SCORE,
        BL_FLUSH
    };
    static const enum statusfields threeline_row2[] = {
        BL_ALIGN, BL_GOLD, BL_HP, BL_HPMAX, BL_ENE, BL_ENEMAX, BL_AC, BL_XP,
        BL_EXP, BL_HD, BL_HUNGER, BL_CAP, BL_FLUSH
    };
    static const enum statusfields threeline_row3[] = {
        BL_LEVELDESC, BL_TIME, BL_CONDITION, BL_WEAPON, BL_ARMOR, BL_TERRAIN,
        BL_VERS, BL_FLUSH
    };

    static const enum statusfields singleline_all[] = {
        BL_TITLE, BL_STR, BL_DX, BL_CO, BL_IN, BL_WI, BL_CH, BL_ALIGN, BL_SCORE,
        BL_LEVELDESC, BL_GOLD, BL_HP, BL_HPMAX, BL_ENE, BL_ENEMAX, BL_AC, BL_XP,
        BL_EXP, BL_HD, BL_TIME, BL_HUNGER, BL_CAP, BL_CONDITION,
        BL_WEAPON, BL_ARMOR, BL_TERRAIN, BL_VERS, BL_FLUSH
    };

    if (g_flutter_status_layout == FLUTTER_STATUS_LAYOUT_SINGLE_COMPACT) {
        build_single_compact_status_line(line1, sizeof(line1));
    } else if (g_flutter_status_layout == FLUTTER_STATUS_LAYOUT_SINGLE_ALL) {
        append_field_sequence(line1, sizeof(line1), singleline_all);
    } else if (iflags.wc2_statuslines >= 3) {
        append_field_sequence(line1, sizeof(line1), threeline_row1);
        append_field_sequence(line2, sizeof(line2), threeline_row2);
        append_field_sequence(line3, sizeof(line3), threeline_row3);
    } else {
        append_field_sequence(line1, sizeof(line1), twoline_row1);
        append_field_sequence(line2, sizeof(line2), twoline_row2);
    }
    
    flutter_curs(2 /* WIN_STATUS */, 1, 0);
    flutter_putstr(2 /* WIN_STATUS */, 0, line1);
    
    flutter_curs(2 /* WIN_STATUS */, 1, 1);
    flutter_putstr(2 /* WIN_STATUS */, 0, line2);

    flutter_curs(2 /* WIN_STATUS */, 1, 2);
    flutter_putstr(2 /* WIN_STATUS */, 0, line3);
}

static void flutter_status_update(int idx, genericptr_t ptr, int chg, int percent, int color, unsigned long *colormasks) {
    extern const char *status_fieldfmt[MAXBLSTATS];
    char *text = (char *) ptr;
    if (idx == BL_FLUSH) {
        flutter_status_flush();
    } else if (idx >= 0 && idx < MAXBLSTATS) {
        if (idx == BL_HP) {
            flutter_hp_percent = percent;
            flutter_hp_color = color;
        }
        if (idx == BL_CONDITION) {
            long *condptr = (long *) ptr;
            long cond = condptr ? *condptr : 0L;
            flutter_cond_hilites = colormasks;
            snprintf(flutter_status_vals[idx], sizeof(flutter_status_vals[idx]), "%ld", cond);
            flutter_status_colors[idx] = color;
        } else if (idx == BL_GOLD && text) {
            const char *val_only = strchr(text, ':') ? strchr(text, ':') + 1 : text;
            const char* fmt = status_fieldfmt[idx] ? status_fieldfmt[idx] : (g_language_is_jp ? " 金貨:%s" : " %s");
            if (strstr(fmt, "金貨")) {
                // 日本語モード: status_fieldfmt[BL_GOLD] は " 金貨:%s"
                // val_only ("7") を適用して " 金貨:7" とし、二重コロンを防止する
                snprintf(flutter_status_vals[idx], sizeof(flutter_status_vals[idx]), fmt, val_only);
            } else {
                // 英語モード: status_fieldfmt[BL_GOLD] は " %s"
                // NetHack本家標準の "$:<gold>" (例: " $:7") を構成する
                snprintf(flutter_status_vals[idx], sizeof(flutter_status_vals[idx]), " $:%s", val_only);
            }
            flutter_status_colors[idx] = color;
        } else {
            const char* fmt = status_fieldfmt[idx] ? status_fieldfmt[idx] : "%s";
            snprintf(flutter_status_vals[idx], sizeof(flutter_status_vals[idx]), fmt, text ? text : "");
            flutter_status_colors[idx] = color;
        }
    }
}

// ----------------------------------------------------
// スレッド起動関数
// ----------------------------------------------------

struct StartArgs {
    char path[512];
    char username[256];
};

#ifdef FLUTTER_WIN32
static unsigned __stdcall NetHackThreadFuncWin32(void* arg) {
    struct StartArgs* args = (struct StartArgs*)arg;
    LOGD("NetHack Thread Function is RUNNING! Chdir to: %s", args->path);

    wchar_t wpath[MAX_PATH];
    if (MultiByteToWideChar(CP_UTF8, 0, args->path, -1, wpath, MAX_PATH) > 0) {
        if (_wchdir(wpath) != 0) {
            LOGE("_wchdir failed in thread! errno=%d", errno);
        }
    } else {
        if (chdir(args->path) != 0) {
            LOGE("chdir failed in thread! errno=%d", errno);
        }
    }

    // sysconf ファイルを毎回最新の完全正当内容で確実に更新・展開
    FILE* f_syscf = fopen("sysconf", "w");
    if (f_syscf) {
        fputs("# NetHack 5.0 System Configuration File\n"
              "WIZARDS=*\n"
              "EXPLORERS=*\n"
              "SHELLERS=*\n"
              "SUPPORT=https://satokiyon.github.io/darthack-site/\n"
              "MAXPLAYERS=25\n"
              "PERSMAX=10\n"
              "POINTSMIN=1\n"
              "PERS_IS_UID=0\n"
              "ENTRYMAX=100\n"
              "MAX_REROLL_RATE=10\n"
              "SEDUCE=1\n"
              "HIDEUSAGE=0\n"
              "DUMPLOGFILE=dumplogs/dump_%t_%T.txt\n", f_syscf);
        fclose(f_syscf);
        LOGD("sysconf file updated to latest valid content at: sysconf");
    }
    _mkdir("dumplogs");

    // perm ファイルが存在しなければ自動作成して getlock() での Fatal 終了を完全防止
    FILE* f_perm = fopen("perm", "r");
    if (!f_perm) {
        f_perm = fopen("perm", "w");
        if (f_perm) {
            fputs("# NetHack 5.0 Permanent Locks File\n", f_perm);
            fclose(f_perm);
            LOGD("perm file created at: perm");
        }
    } else {
        fclose(f_perm);
    }

    HijackWindowProcs();

    char* params[2];
    params[0] = "nethack";
    params[1] = NULL;

    LOGD("Calling NetHackMain... (initial svp.plname='%s')", svp.plname);
    extern int NetHackMain(int argc, char** argv);
    NetHackMain(1, params);

    debuglog("NetHackMain exited.");
    if (g_exit_cb && !g_exit_notified) {
        g_exit_notified = 1;
        g_exit_cb("");
    }
    free(args);
    return 0;
}
#else
static void* NetHackThreadFunc(void* arg) {
    struct StartArgs* args = (struct StartArgs*)arg;
    LOGD("NetHack Thread Function is RUNNING! Chdir to: %s", args->path);

    if (chdir(args->path) != 0) {
        LOGE("chdir failed in thread! errno=%d", errno);
    }

    // sysconf ファイルを毎回最新の完全正当内容で確実に更新・展開
    char syscf_path[512];
    snprintf(syscf_path, sizeof(syscf_path), "%s/sysconf", args->path);
    FILE* f_syscf = fopen(syscf_path, "w");
    if (f_syscf) {
        fputs("# NetHack 5.0 System Configuration File\n"
              "WIZARDS=*\n"
              "EXPLORERS=*\n"
              "SHELLERS=*\n"
              "SUPPORT=https://satokiyon.github.io/darthack-site/\n"
              "MAXPLAYERS=25\n"
              "PERSMAX=10\n"
              "POINTSMIN=1\n"
              "PERS_IS_UID=0\n"
              "ENTRYMAX=100\n"
              "MAX_REROLL_RATE=10\n"
              "SEDUCE=1\n"
              "HIDEUSAGE=0\n"
              "DUMPLOGFILE=dumplogs/dump_%t_%T.txt\n", f_syscf);
        fclose(f_syscf);
        LOGD("sysconf file updated to latest valid content at: %s", syscf_path);
    }
    {
        char dumplog_dir[512];
        snprintf(dumplog_dir, sizeof(dumplog_dir), "%s/dumplogs", args->path);
        mkdir(dumplog_dir, 0755);
    }

    // perm ファイルが存在しなければ自動作成して getlock() での Fatal 終了を完全防止
    char perm_path[512];
    snprintf(perm_path, sizeof(perm_path), "%s/perm", args->path);
    FILE* f_perm = fopen(perm_path, "r");
    if (!f_perm) {
        f_perm = fopen(perm_path, "w");
        if (f_perm) {
            fputs("# NetHack 5.0 Permanent Locks File\n", f_perm);
            fclose(f_perm);
            LOGD("perm file created at: %s", perm_path);
        }
    } else {
        fclose(f_perm);
    }

    HijackWindowProcs();

    char* params[2];
    params[0] = "nethack";
    params[1] = NULL;

    LOGD("Calling NetHackMain... (initial svp.plname='%s')", svp.plname);
    extern int NetHackMain(int argc, char** argv);
    NetHackMain(1, params);

    debuglog("NetHackMain exited.");
    if (g_exit_cb && !g_exit_notified) {
        g_exit_notified = 1;
        g_exit_cb("");
    }
    free(args);
    return NULL;
}
#endif

NH_EXPORT void StartNetHackFlutter(const char* path, const char* username) {
    LOGD("StartNetHackFlutter: path=%s, user=%s", path, username);

    g_exit_notified = 0;
    g_last_hero_x = -1;
    g_last_hero_y = -1;
    g_anim_turn_id = 0;
    g_projectile_anim_active = 0;

    struct StartArgs* args = malloc(sizeof(struct StartArgs));
    if (!args) {
        LOGE("Failed to malloc StartArgs!");
        return;
    }
    strncpy(args->path, path, sizeof(args->path) - 1);
    strncpy(args->username, username, sizeof(args->username) - 1);

#ifdef FLUTTER_WIN32
    uintptr_t handle = _beginthreadex(NULL, 8 * 1024 * 1024, NetHackThreadFuncWin32, args, 0, NULL);
    if (handle == 0) {
        LOGE("Failed to create NetHack thread via _beginthreadex!");
        free(args);
    } else {
        CloseHandle((HANDLE)handle);
        LOGD("NetHack thread spawned successfully with 8MB stack (Win32).");
    }
#else
    pthread_t thread;
    pthread_attr_t attr;
    pthread_attr_init(&attr);
    // NetHack Cコアの巨大なスタック消費に耐えるため 8MB に拡張
    pthread_attr_setstacksize(&attr, 8 * 1024 * 1024);

    int rc = pthread_create(&thread, &attr, NetHackThreadFunc, args);
    pthread_attr_destroy(&attr);

    if (rc != 0) {
        LOGE("Failed to create NetHack thread! rc=%d", rc);
        free(args);
    } else {
        pthread_detach(thread);
        LOGD("NetHack thread spawned successfully with 8MB stack.");
    }
#endif
}

extern void prscore(int argc, char **argv);

NH_EXPORT const char* GetTopTenTextFlutter(void) {
    g_topten_capture_buf[0] = '\0';

    winid old_toptenwin = gt.toptenwin;
    gt.toptenwin = 9999;
    g_is_topten_capturing = 1;

    char *score_argv[2];
    score_argv[0] = "scores";
    score_argv[1] = "-sall";
    prscore(2, score_argv);

    g_is_topten_capturing = 0;
    gt.toptenwin = old_toptenwin;

    return g_topten_capture_buf;
}

NH_EXPORT void TriggerDatabaseSearchFlutter(void) {
    extern void cmdq_add_key(int q, char key);
    cmdq_add_key(0 /* CQ_CANNED */, '?');
    int key = '/';
    SendKeysToFlutter(&key, 1);
}

#ifndef NETHACK_BUILD_ID
#define NETHACK_BUILD_ID "unknown_build"
#endif

NH_EXPORT const char* flutter_get_build_id(void) {
    return NETHACK_BUILD_ID;
}

NH_EXPORT void flutter_trigger_autosave(void) {
    /* No-op: Background autosave has been disabled to prevent file corruption during OS process kill. */
}

NH_EXPORT void flutter_set_autosave_settings(int enabled, int interval_turns) {
    g_autosave_enabled = enabled;
    g_autosave_interval = interval_turns;
    debuglog("flutter_set_autosave_settings: enabled=%d, interval=%d", enabled, interval_turns);
}

NH_EXPORT void flutter_lookup_key_description(int code) {
    dowhatdoes_key((char)code);
}

NH_EXPORT void SetAnimationSettingsFlutter(int32_t enabled, int32_t speed_mode) {
    g_anim_enabled = enabled ? 1 : 0;
    g_anim_speed_mode = speed_mode;
    debuglog("SetAnimationSettingsFlutter: enabled=%d, speed_mode=%d", g_anim_enabled, g_anim_speed_mode);
}





