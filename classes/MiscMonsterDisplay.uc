//=============================================================================
// Monster display. Client-side actor that draws the MiscMonster frames on a static quad,
// the same way DoomPawns' DPawnDisplay does. It faces the local camera and swaps in the current frame as its skin.
// Shared by every monster species in this package.
//=============================================================================
class MiscMonsterDisplay extends DPawnDisplay
	Transient;

// Height of the quad centre above the pawn's centre. Lifts the quad so its base meets the ground.
var() float FeetOffset;

simulated function Tick(float DeltaTime)
{
	local Actor ViewActor;
	local vector CamLoc;
	local rotator CamRot, FaceRot;
	local PlayerController PC;
	local Texture Frame;
	local int Relative, Octant, Index;
	local MiscMonster T;

	T = MiscMonster(Renderer);
	if (T == None)
	{
		Destroy();
		return;
	}
	if (Level.NetMode == NM_DedicatedServer)
	{
		Disable('Tick');
		return;
	}
	// Clients run the death state here, as DPawnDisplay does, so this quad lives DeathSpeed seconds.
	if (T.bDidDied && !bHasDied)
	{
		bHasDied = True;
		if (Level.NetMode == NM_Client)
			T.GoToState('Dying');
	}
	// DPawnDisplay.Initialized copies the pawn's bUnlit, which is False for DoomPawns, so set it here.
	bUnlit = True;

	Relative = 0;
	PC = Level.GetLocalPlayerController();
	if (PC != None)
	{
		PC.PlayerCalcView(ViewActor, CamLoc, CamRot);
		FaceRot = rotator(CamLoc - T.Location);
		// Angle of the cat's facing away from the camera direction, 0 = facing the camera.
		// Reversed from the yaw difference: the side frames face screen-left, so a cat turned
		// towards screen-right must use the mirrored octants 5-7.
		Relative = (FaceRot.Yaw - T.Rotation.Yaw) & 65535;
		FaceRot.Pitch = 0;
		FaceRot.Roll = 0;
		SetRotation(FaceRot);
	}
	SetLocation(T.Location + vect(0,0,1) * FeetOffset);

	Octant = ((Relative + 4096) >> 13) & 7;
	Index = T.GetFrameIndex(Octant);

	Frame = T.GetFrame(Index);
	if (Frame != None)
		Skins[0] = Frame;
}

defaultproperties
{
	DrawType=DT_StaticMesh
	StaticMesh=StaticMesh'DoomPawns2k4.NormalMesh'
	Style=STY_Masked
	bUnlit=True
	bAlwaysTick=True
	RemoteRole=ROLE_None
	bOwnerNoSee=False
	Physics=PHYS_None
	bTrailerAllowRotation=False
	FeetOffset=76
}
