// CS:GO Legacy (1.38.8.1) — SourceMod 1.11. Listen-server host vs bots only.
// No Windows hotkeys. Only the current movement command is changed.
#pragma semicolon 1
#pragma newdecls required
#include <sourcemod>
#include <sdktools>

public Plugin myinfo = {
    name = "Local SpeedStop",
    author = "Codex",
    description = "Ground-speed feedback for the local CS:GO bot practice host",
    version = "1.0.0",
    url = ""
};

#define MOVE_BITS (IN_FORWARD | IN_BACK | IN_MOVELEFT | IN_MOVERIGHT)
#define SPEED_EPS 0.001

bool g_Enabled = true;
bool g_Local;
bool g_Hud;
float g_NextHud;
Handle g_HudChannel;

// Item definition index, primary and alternate maximum speeds. From the local
// csgo/scripts/items/items_game.txt. A non-firearm never initiates a stop.
static const int Guns[][] = {
    {1,230,230}, {2,240,240}, {3,240,240}, {4,240,240},
    {7,215,215}, {8,220,150}, {9,200,100}, {10,220,220}, {11,215,120},
    {13,215,215}, {14,195,195}, {16,225,225}, {17,240,240}, {19,230,230},
    {23,235,220}, {24,230,230}, {25,215,215}, {26,240,240}, {27,225,225},
    {28,150,150}, {29,210,210}, {30,240,240}, {32,240,240}, {33,220,220},
    {34,240,240}, {35,220,220}, {36,240,240}, {38,215,120}, {39,210,150},
    {40,230,230}, {60,225,225}, {61,240,240}, {63,240,240}, {64,180,220}
};
static const char Labels[][] = {
    "Deagle", "Dual Berettas", "Five-SeveN", "Glock",
    "AK-47", "AUG", "AWP", "FAMAS", "G3SG1",
    "Galil", "M249", "M4A4", "MAC-10", "P90",
    "MP5-SD", "UMP-45", "XM1014", "Bizon", "MAG-7",
    "Negev", "Sawed-Off", "Tec-9", "P2000", "MP7",
    "MP9", "Nova", "P250", "SCAR-20", "SG 553",
    "SSG 08", "M4A1-S", "USP-S", "CZ75-Auto", "R8"
};
int g_Row[65];  // 0 means unsupported, otherwise table index + 1.

// The input values supplied by OnPlayerRunCmd describe intent, NOT real speed.
// Read the player's velocity separately. No speed extrapolation or key timer.
float ReadSpeed(int client, float v[3]) {
    GetEntPropVector(client, Prop_Data, "m_vecAbsVelocity", v);
    return SquareRoot(v[0]*v[0] + v[1]*v[1]);
}

float GetLine(int client, int &row, bool &alt) {
    row = -1;
    alt = false;
    int gun = GetEntPropEnt(client, Prop_Send, "m_hActiveWeapon");
    if (gun <= MaxClients || !IsValidEntity(gun)
        || !HasEntProp(gun, Prop_Send, "m_iItemDefinitionIndex"))
        return 0.0;
    int id = GetEntProp(gun, Prop_Send, "m_iItemDefinitionIndex") & 0xffff;
    if (id < 1 || id >= sizeof(g_Row) || !g_Row[id])
        return 0.0;
    row = g_Row[id] - 1;
    if (id == 8 || id == 9 || id == 11 || id == 38 || id == 39 || id == 40) {
        alt = GetEntProp(client, Prop_Send, "m_bIsScoped") != 0;
    } else if ((id == 23 || id == 64) && HasEntProp(gun, Prop_Send, "m_weaponMode")) {
        alt = GetEntProp(gun, Prop_Send, "m_weaponMode") == 1;
    }
    return float(Guns[row][alt ? 2 : 1]) * 0.34;
}

// Decision state is kept for the one local player only. Nothing is latched in
// user input: on the next command, returning false is equivalent to releasing.
int g_LastMove, g_LastAxis, g_Released, g_Turn, g_Wait, g_Due;
int g_Count, g_Result;
float g_Start, g_End, g_LastLine;
bool g_Applied;

void ResetMotion() {
    if (g_Due != 0) g_Result = 5;
    g_LastMove = g_LastAxis = g_Due = g_Wait = 0;
    g_Released = g_Turn = -100000;
    g_Applied = false;
}

void EndStop(float speed, int result) {
    g_End = speed;
    g_Due = 0;
    g_Result = result;
}

// Positive return means issue counter-movement for this command only.
// A new manual input always wins, including a same-key retap or opposing keys.
bool NeedBrake(int n, int movement, float speed, float line, float dt) {
    int axis = 0;
    if (movement & (IN_MOVELEFT | IN_MOVERIGHT)) axis |= 1;
    if (movement & (IN_FORWARD | IN_BACK)) axis |= 2;
    if (movement != 0) {
        if (g_Due != 0) EndStop(speed, 3);
        int gap = n - g_Released;
        bool overlap = ((movement & IN_MOVELEFT) && (g_LastMove & IN_MOVERIGHT))
                    || ((movement & IN_MOVERIGHT) && (g_LastMove & IN_MOVELEFT))
                    || ((movement & IN_FORWARD) && (g_LastMove & IN_BACK))
                    || ((movement & IN_BACK) && (g_LastMove & IN_FORWARD));
        if (movement != g_LastMove && (overlap || (g_LastMove == 0
            && (axis & g_LastAxis) && gap >= 0 && float(gap)*dt <= 0.110))) {
            g_Turn = n;
            g_Wait = (overlap ? 0 : gap) + RoundToCeil(0.020 / dt);
            int minimum = RoundToCeil(0.035 / dt);
            int maximum = RoundToCeil(0.125 / dt);
            if (g_Wait < minimum) g_Wait = minimum;
            if (g_Wait > maximum) g_Wait = maximum;
        }
        g_LastMove = movement;
        g_LastAxis = axis;
        return false;
    }
    if (g_LastMove != 0) {
        g_LastMove = 0;
        g_Released = n;
        g_Count = 0;
        g_Start = g_End = speed;
        g_Result = 1;
        int wait = RoundToCeil(0.015 / dt);
        if (float(n - g_Turn)*dt <= 0.240 && g_Wait > wait)
            wait = g_Wait;
        g_Due = n + wait;
    }
    if (g_Due == 0) return false;
    g_LastLine = line;
    g_End = speed;
    if (line <= 0.0 || speed <= line + SPEED_EPS) {
        EndStop(speed, line <= 0.0 ? 5 : 2);
        return false;
    }
    if (n < g_Due) return false;
    // Upper bound only in case a game mode, platform or external force prevents
    // braking. Normal stops finish on the first measured in-range sample.
    if (float(n - g_Due) * dt >= 0.200) {
        EndStop(speed, 4);
        return false;
    }
    g_Count++;
    return true;
}

void CounterVector(float vx, float vy, float speed, float yaw, float &forwardMove, float &sideMove) {
    float a = DegToRad(yaw);
    float cs = Cosine(a), sn = Sine(a);
    // Forward=(cos,sin), right=(sin,-cos). Cancel the world-space velocity
    // even after the player has turned to face a different direction.
    forwardMove = -450.0 * (vx*cs + vy*sn) / speed;
    sideMove = -450.0 * (vx*sn - vy*cs) / speed;
    if (FloatAbs(forwardMove) < 0.01) forwardMove = 0.0;
    if (FloatAbs(sideMove) < 0.01) sideMove = 0.0;
}

void RefreshLocal() {
    g_Local = !IsDedicatedServer() && GetEngineVersion() == Engine_CSGO;
    for (int i = 2; i <= MaxClients && g_Local; i++) {
        if (IsClientInGame(i) && !IsFakeClient(i))
            g_Local = false;
    }
    if (!g_Local) ResetMotion();
}

public void OnPluginStart() {
    for (int i = 0; i < sizeof(Guns); i++) g_Row[Guns[i][0]] = i + 1;
    g_HudChannel = CreateHudSynchronizer();
    RegConsoleCmd("sm_jt", Toggle, "Toggle local counter-movement.");
    RegConsoleCmd("sm_jt_info", Info, "Report active weapon, speed and last stop.");
    RegConsoleCmd("sm_jt_show", Show, "Toggle the live speed display.");
    ResetMotion();
    RefreshLocal();
}

public void OnMapStart() {
    ResetMotion();
    g_NextHud = g_Start = g_End = g_LastLine = 0.0;
    g_Count = g_Result = 0;
    RefreshLocal();
}

public void OnClientPutInServer(int client) {
    if (client == 1) ResetMotion();
    RefreshLocal();
}

public void OnClientDisconnect_Post(int client) {
    if (client == 1) ResetMotion();
    RefreshLocal();
}

bool HostReady() {
    return g_Local && IsClientInGame(1) && !IsFakeClient(1);
}

public Action OnPlayerRunCmd(int client, int &buttons, int &impulse, float vel[3],
    float angles[3], int &weapon, int &subtype, int &cmdnum, int &tickcount, int &seed, int mouse[2]) {
    if (client != 1 || !HostReady()) return Plugin_Continue;
    g_Applied = false;
    if (!IsPlayerAlive(client) || GetClientTeam(client) < 2) {
        ResetMotion();
        return Plugin_Continue;
    }

    float v[3];
    float speed = ReadSpeed(client, v);
    int row;
    bool alt;
    float line = GetLine(client, row, alt);
    if (g_Hud && GetGameTime() >= g_NextHud) {
        Display(client, true, row, alt, speed, line);
        g_NextHud = GetGameTime() + 0.10;
    }
    int flags = GetEntityFlags(client);
    if (!g_Enabled || line <= 0.0 || !(flags & FL_ONGROUND)
        || (flags & (FL_FROZEN | FL_WATERJUMP | FL_ONTRAIN))
        || (buttons & (IN_JUMP | IN_USE)) || GetEntityMoveType(client) != MOVETYPE_WALK
        || (HasEntProp(client, Prop_Data, "m_nWaterLevel")
            && GetEntProp(client, Prop_Data, "m_nWaterLevel") >= 2)
        || (HasEntProp(client, Prop_Send, "m_bIsControllingBot")
            && GetEntProp(client, Prop_Send, "m_bIsControllingBot"))) {
        ResetMotion();
        return Plugin_Continue;
    }
    int move = buttons & MOVE_BITS;
    if (vel[0] > 0.01) move |= IN_FORWARD;
    if (vel[0] < -0.01) move |= IN_BACK;
    if (vel[1] > 0.01) move |= IN_MOVERIGHT;
    if (vel[1] < -0.01) move |= IN_MOVELEFT;
    if (!NeedBrake(cmdnum, move, speed, line, GetTickInterval()))
        return Plugin_Continue;

    CounterVector(v[0], v[1], speed, angles[1], vel[0], vel[1]);
    if (vel[0] > 0.0) buttons |= IN_FORWARD;
    if (vel[0] < 0.0) buttons |= IN_BACK;
    if (vel[1] > 0.0) buttons |= IN_MOVERIGHT;
    if (vel[1] < 0.0) buttons |= IN_MOVELEFT;
    g_Applied = true;
    return Plugin_Changed;
}

public void OnPlayerRunCmdPost(int client, int buttons, int impulse, const float vel[3],
    const float angles[3], int weapon, int subtype, int cmdnum, int tickcount, int seed, const int mouse[2]) {
    if (client != 1 || !g_Applied) return;
    g_Applied = false;
    if (!HostReady() || !IsPlayerAlive(client)) {
        ResetMotion();
        return;
    }
    float v[3];
    int row;
    bool alt;
    g_End = ReadSpeed(client, v);
    g_LastLine = GetLine(client, row, alt);
    if (g_LastLine <= 0.0 || g_End <= g_LastLine + SPEED_EPS)
        EndStop(g_End, g_LastLine <= 0.0 ? 5 : 2);
}

void Display(int client, bool overlay, int row, bool alt, float speed, float line) {
    char gun[40], state[40], message[256];
    if (row >= 0) Format(gun, sizeof(gun), "%s%s", Labels[row], alt ? " (ALT)" : "");
    else strcopy(gun, sizeof(gun), "非枪械 / 暂停");
    switch (g_Result) {
        case 1: strcopy(state, sizeof(state), "减速中");
        case 2: strcopy(state, sizeof(state), "已达速度线");
        case 3: strcopy(state, sizeof(state), "手动接管");
        case 4: strcopy(state, sizeof(state), "超时停止");
        case 5: strcopy(state, sizeof(state), "已中止");
        default: strcopy(state, sizeof(state), "待命");
    }
    Format(message, sizeof(message), "JT %s  %s  %.1f / %.1f u/s\n%s  %.1f -> %.1f  (%.1f)  %d ticks",
        g_Enabled ? "ON" : "OFF", gun, speed, line, state, g_Start, g_End, g_LastLine, g_Count);
    if (overlay) {
        if (g_HudChannel == null) {
            PrintHintText(client, "%s", message);
            return;
        }
        SetHudTextParams(0.025, 0.68, 0.24, 215, 242, 255, 255, 0, 0.0, 0.0, 0.0);
        ShowSyncHudText(client, g_HudChannel, "%s", message);
    } else {
        ReplyToCommand(client, "%s", message);
    }
}

bool CommandAllowed(int client) {
    if (client != 0 && client != 1) return false;
    RefreshLocal();
    if (HostReady()) return true;
    ReplyToCommand(client, "[JT] 仅在本机单人机器人对局中启用。");
    return false;
}

public Action Toggle(int client, int args) {
    if (CommandAllowed(client)) {
        g_Enabled = !g_Enabled;
        ResetMotion();
        ReplyToCommand(client, "[JT] %s", g_Enabled ? "ON" : "OFF");
    }
    return Plugin_Handled;
}

public Action Show(int client, int args) {
    if (CommandAllowed(client)) {
        g_Hud = !g_Hud;
        g_NextHud = 0.0;
        if (!g_Hud && g_HudChannel != null) ClearSyncHud(1, g_HudChannel);
        ReplyToCommand(client, "[JT] HUD %s", g_Hud ? "ON" : "OFF");
    }
    return Plugin_Handled;
}

public Action Info(int client, int args) {
    if (CommandAllowed(client)) {
        int row;
        bool alt;
        float v[3];
        float line = GetLine(1, row, alt);
        Display(client, false, row, alt, ReadSpeed(1, v), line);
    }
    return Plugin_Handled;
}
