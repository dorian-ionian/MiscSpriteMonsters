class TigerFighter extends DoomPawns;

// Sprite-based tiger built from the AI-generated turnaround sheets (idle, two walk steps, attack).
// The TigerDisplay (RenderingClass) draws the frames; the server picks the animation set and advances AnimFrame.
// Frame layout (octant 0 = facing the camera, 4 = back, 5-7 mirrors of 3-1):
//   Idle   0-7   one pose per octant
//   Walk   8-23  two steps per octant: 8 + Octant * 2 + AnimFrame
//   Attack 24-31 one pose per octant
// Pain and death reuse the idle poses.

const SET_Idle = 0;
const SET_Attack = 1;
const SET_Pain = 2;
const SET_Death = 3;
const SET_Walk = 4;

var Texture Frames[32];
var int AnimFrame;

var int AnimSet;
var int AnimFirst, AnimLast;
var float FrameDelay, FrameAccum;
var bool bLoopAnim, bHoldLast;
var bool bMelee;
var float ChatterTime;

replication
{
	unreliable if (Role == ROLE_Authority)
		AnimFrame, AnimSet;
}

simulated function PostBeginPlay()
{
	Super.PostBeginPlay();
	// The visible body is the Render display quad (TigerDisplay), so the pawn's own draw is hidden.
	SetDrawType(DT_None);
	if (Role == ROLE_Authority)
	{
		PlaySound(sound'DoomPawns2k4.Baron.DSBRSSIT', SLOT_Talk);
		SetFrameRange(0, 0, 1, true, SET_Idle, false);
		ChatterTime = 3 + FRand() * 4;
	}
}

// Frame texture for the display actor. Frames is too large to index from another class.
simulated function Texture GetFrame(int Index)
{
	if (Index < 0 || Index >= ArrayCount(Frames))
		return None;
	return Frames[Index];
}

// Frame index for the current set and step, given the viewing octant (0 = tiger faces the camera).
simulated function int GetFrameIndex(int Octant)
{
	if (AnimSet == SET_Walk)
		return 8 + Octant * 2 + AnimFrame;
	if (AnimSet == SET_Attack)
		return 24 + Octant;
	return Octant;
}

// Standing still plays the idle poses. Moving plays the walk steps.
function UpdateStance()
{
	if (AnimSet != SET_Idle && AnimSet != SET_Walk)
		return;
	if (VSize(Velocity) > 20)
	{
		if (AnimSet != SET_Walk)
			SetFrameRange(0, 1, 6, true, SET_Walk, false);
	}
	else if (AnimSet != SET_Idle)
		SetFrameRange(0, 0, 1, true, SET_Idle, false);
}

simulated event Tick(float DeltaTime)
{
	Super.Tick(DeltaTime);
	if (Role == ROLE_Authority)
	{
		UpdateStance();
		AdvanceFrames(DeltaTime);
		if ((AnimSet == SET_Idle || AnimSet == SET_Walk) && Health > 0)
		{
			ChatterTime -= DeltaTime;
			if (ChatterTime <= 0)
			{
				PlaySound(sound'DoomPawns2k4.Baron.DSBRSSIT', SLOT_Talk);
				ChatterTime = 4 + FRand() * 4;
			}
		}
	}
}

function SetFrameRange(int First, int Last, float Rate, bool bLoop, int NewSet, bool bHold)
{
	AnimSet = NewSet;
	AnimFirst = First;
	AnimLast = Last;
	FrameDelay = 1.0 / Rate;
	FrameAccum = 0;
	bLoopAnim = bLoop;
	bHoldLast = bHold;
	AnimFrame = First;
}

function AdvanceFrames(float DeltaTime)
{
	FrameAccum += DeltaTime;
	if (FrameAccum < FrameDelay)
		return;
	FrameAccum = 0;
	if (AnimFrame < AnimLast)
		AnimFrame++;
	else if (bLoopAnim)
		AnimFrame = AnimFirst;
	else if (!bHoldLast)
		SetFrameRange(0, 0, 1, true, SET_Idle, false);
}

// DoomController calls PlayMyAnim('Melee' or 'Fire') and sleeps for the returned length.
// Walk and still are handled by UpdateStance from Tick, so they only return.
function float PlayMyAnim(name MyAnimName)
{
	if (MyAnimName == 'Walk' || MyAnimName == 'Fall')
	{
		AnimChange = 0;
		return 0;
	}
	if (MyAnimName == 'Still')
	{
		AnimChange = 1;
		return 0;
	}

	bMelee = (MyAnimName == 'Melee');
	AnimChange = 2;
	// One attack pose per octant, shown for half a second.
	SetFrameRange(0, 0, 2, false, SET_Attack, false);
	PlaySound(sound'DoomPawns2k4.Imp.DSSLOP', SLOT_Talk);
	// The hit lands halfway through the attack pose.
	CallTimer(0.25, false);
	return 0.5;
}

// Runs from the display timer at the attack hit point.
function TimedReply()
{
	if (Controller == None)
		return;
	Controller.Target = Controller.Enemy;
	if (bMelee)
		MeleeDamageTarget(GetFromRange(DeMeleeDamage), vect(0,0,0));
	else
		FireProj(vect(1,0,0));
}

function PlayTakeHit(vector HitLocation, int Damage, class<DamageType> DamageType)
{
	Super.PlayTakeHit(HitLocation, Damage, DamageType);
	if (Role == ROLE_Authority && AnimSet != SET_Attack && AnimSet != SET_Death)
		SetFrameRange(0, 0, 4, false, SET_Pain, false);
}

// Death holds the last idle pose until the display's LifeSpan (DeathSpeed) runs out.
event PlayDying(class<DamageType> DamageType, vector HitLoc)
{
	if (Role == ROLE_Authority)
		SetFrameRange(0, 0, 1, false, SET_Death, true);
	Super.PlayDying(DamageType, HitLoc);
}

defaultproperties
{
	RenderingClass=Class'TigerMonstersV1.TigerDisplay'
	bCarcassMe=False
	Health=200
	MeleeRange=70
	DeMeleeDamage=(Min=15,Max=15)
	bHasMelee=True
	bHasRangedAttack=False
	PauseAfterShooting=1.5
	GroundSpeed=300
	CollisionRadius=32
	CollisionHeight=44
	DrawScale=1.0
	FrameDelay=0.1
	HitSound1=Sound'DoomPawns2k4.Imp.DSDMPAIN'
	HitSound2=Sound'DoomPawns2k4.Imp.DSDMPAIN'
	Die=Sound'DoomPawns2k4.Baron.DSBRSDTH'
	Die2=Sound'DoomPawns2k4.Baron.DSBRSDTH'
	Frames(0)=Texture'TigerMonstersV1.Tiger.TG000'
	Frames(1)=Texture'TigerMonstersV1.Tiger.TG001'
	Frames(2)=Texture'TigerMonstersV1.Tiger.TG002'
	Frames(3)=Texture'TigerMonstersV1.Tiger.TG003'
	Frames(4)=Texture'TigerMonstersV1.Tiger.TG004'
	Frames(5)=Texture'TigerMonstersV1.Tiger.TG005'
	Frames(6)=Texture'TigerMonstersV1.Tiger.TG006'
	Frames(7)=Texture'TigerMonstersV1.Tiger.TG007'
	Frames(8)=Texture'TigerMonstersV1.Tiger.TG008'
	Frames(9)=Texture'TigerMonstersV1.Tiger.TG009'
	Frames(10)=Texture'TigerMonstersV1.Tiger.TG010'
	Frames(11)=Texture'TigerMonstersV1.Tiger.TG011'
	Frames(12)=Texture'TigerMonstersV1.Tiger.TG012'
	Frames(13)=Texture'TigerMonstersV1.Tiger.TG013'
	Frames(14)=Texture'TigerMonstersV1.Tiger.TG014'
	Frames(15)=Texture'TigerMonstersV1.Tiger.TG015'
	Frames(16)=Texture'TigerMonstersV1.Tiger.TG016'
	Frames(17)=Texture'TigerMonstersV1.Tiger.TG017'
	Frames(18)=Texture'TigerMonstersV1.Tiger.TG018'
	Frames(19)=Texture'TigerMonstersV1.Tiger.TG019'
	Frames(20)=Texture'TigerMonstersV1.Tiger.TG020'
	Frames(21)=Texture'TigerMonstersV1.Tiger.TG021'
	Frames(22)=Texture'TigerMonstersV1.Tiger.TG022'
	Frames(23)=Texture'TigerMonstersV1.Tiger.TG023'
	Frames(24)=Texture'TigerMonstersV1.Tiger.TG024'
	Frames(25)=Texture'TigerMonstersV1.Tiger.TG025'
	Frames(26)=Texture'TigerMonstersV1.Tiger.TG026'
	Frames(27)=Texture'TigerMonstersV1.Tiger.TG027'
	Frames(28)=Texture'TigerMonstersV1.Tiger.TG028'
	Frames(29)=Texture'TigerMonstersV1.Tiger.TG029'
	Frames(30)=Texture'TigerMonstersV1.Tiger.TG030'
	Frames(31)=Texture'TigerMonstersV1.Tiger.TG031'
}
