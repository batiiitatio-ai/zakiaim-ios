#ifndef ZK_GAMENAMES_H
#define ZK_GAMENAMES_H

/*
  ★ الملف الوحيد اللي بتعدّله لما تلاقي الأسماء الحقيقية من dump.cs
  كل مصفوفة مرتبة بالأولوية: أول اسم موجود في اللعبة هو اللي بيتستخدم.
  أي اسم مش موجود بيتجاهل ويتكتب في اللوج (zk_log.txt).
*/

/* كلاس المدير اللي جواه LocalPlayer + ليست اللاعبين */
static const char *kManagerClasses[] = {
    "PlayerManager",
    "GameManager",
    "MatchManager",
    "PlayerController",
    "GamePlayManager",
    "RoomManager",
    NULL
};

/* كلاس اللاعب نفسه */
static const char *kPlayerClasses[] = {
    "Player",
    "PlayerController",
    "LocalPlayer",
    "Character",
    "Avatar",
    "PlayerEntity",
    NULL
};

/* الحقل الثابت (static) اللي جواه اللاعب بتاعك — على كلاس المدير */
static const char *kLocalPlayerFields[] = {
    "LocalPlayer",
    "localPlayer",
    "LocalPlayerController",
    "m_LocalPlayer",
    "MyPlayer",
    "MainPlayer",
    NULL
};

/* الحقل الثابت اللي جواه كل اللاعبين — على كلاس المدير (List أو Array) */
static const char *kAllPlayersFields[] = {
    "AllPlayers",
    "allPlayers",
    "Players",
    "m_Players",
    "playerList",
    "PlayerList",
    "listPlayers",
    "m_PlayerList",
    NULL
};

/* حقل الفريق (int) جوه كلاس اللاعب — عشان منصوّبش على teammate */
static const char *kTeamFields[] = {
    "team",
    "Team",
    "teamID",
    "TeamID",
    "m_Team",
    "teamId",
    NULL
};

/* حقل الأنيميتور (Animator) جوه كلاس اللاعب — لعظام الرأس/الرقبة */
static const char *kAnimatorFields[] = {
    "animator",
    "Animator",
    "m_Animator",
    "characterAnimator",
    NULL
};

/* هل اللاعب ميّت؟ (اختياري) */
static const char *kDeadFields[] = {
    "isDead",
    "IsDead",
    "isDeath",
    "dead",
    "isAlive",
    "alive",
    NULL
};

/* عظام HumanBodyBones */
enum {
    ZKBoneHips  = 0,
    ZKBoneSpine = 7,
    ZKBoneChest = 8,
    ZKBoneNeck  = 9,
    ZKBoneHead  = 10
};

#endif
