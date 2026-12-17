JC STUDIO PRODUCTIONS
Stand Collection / V3 / Batch 01 Remastered / S001 through S010

REVIEW THE REDESIGN

Open JC_Stands_01_Remastered.html in a browser. Choose a Stand and
switch between Original and Remastered at the same camera angle.
Drag, use the slider or press the arrow keys to rotate. High and Low
show the model from above and below. Use Zoom in to inspect a detail,
then drag to pan. The part count updates with the version.

The viewer includes rendered views of both batches and runs offline.
The Roblox and GLB folders contain only the remastered geometry.
JC_Stands_01_Remastered.png shows the new lineup. Turnarounds contains
four views of each new Stand. Lighting and smooth curves can look
different in Studio.

ROBLOX STUDIO

1. Right-click Workspace in Explorer in a test place. Choose Insert
   from File and select JC_Stands_01_Remastered.rbxm. Select the group
   and press F. The ten models face negative Z in two rows of five.
2. For a single Stand, insert the corresponding .rbxmx from Models.
   The display names and IDs are shared with the original batch. Use
   one version of each Stand in any lookup keyed by name or StandId.
3. Move a complete Stand using PivotTo. Only its transparent PrimaryPart
   is anchored. Touch, queries and collisions are disabled. When adding
   a clone to a follower system, connect its root before unanchoring it.
4. Expand the Details folders under each body section. Each detail has
   a Mount weld. Its C0 stores the offset relative to Part0. Update this
   offset when moving a detail independently.
5. The nine humanoids use six R6 Motor6D joints. The rig's right side
   faces the viewer's left in a front view. If you used animations keyed
   to the original batch's reversed labels, check the shoulders and hips.
   Hermit Violet has its own six-joint rig.

MODEL NOTES

S001  Star Palladium has layered hair, a folded scarf, patterned gold
      shoulders, double rows of glove studs and a star clasp.
S002  The Realm has colored heart inlays, two temple dials, a clock on
      the back and individual ribs along the gold hoses.
S003  Hierarch Emerald has raised latticework, luminous nodes, a vented
      mask and jeweled harness fittings.
S004  Sorcerer's Red has overlapping shoulder and tail feathers, a
      sculpted beak and two-tone flame details.
S005  Silver Cavalier has a fluted visor, layered armor and a decorative
      accessory attached to the right arm.
S006  Hermit Violet retains the Base, Centre and Tip attachments on Root.
      Pose Main coil, Pose Counter coil, Pose Crown and Pose Root braid
      control the four major sections. Pose Left curl and Pose Right
      curl control the two branches. Check fit against your avatar.
S007  Wild Diamond has a crested helmet, heart emblems and ribbed hoses
      extending to the cylinders on its back.
S008  Killer Empress has layered ear panels, sunburst skull badges,
      studded cuffs, boot clasps and a matching back emblem.
S009  The Palm's open glove follows the right arm. The palm, fingertips,
      thumb and luminous inset are separate editable details.
S010  Heaven's Gate has a feathered top hat, jade bow clasp, tailored
      coat panels, sealed pages and an open book on the back.

RIGS AND PERFORMANCE

Use the Roblox files for the Motor6D rigs. Each model includes an
AnimationController and Animator. The GLBs contain colored geometry
grouped by section. The package includes no game scripts, external
asset IDs or animation clips.

StandId, DisplayName, StandTier, BaseIncomePerSecond and RigKind match
the original batch. The economy and mutation settings are unchanged.
Model_counts.csv lists part, motor and GLB triangle counts. All ten
remastered models together contain 4,782 BaseParts including roots,
compared with 2,626 in the first batch. Profile the intended number
of simultaneous Stand copies on your target devices.

Rojo compiled and decoded the collection. Checks covered the primary
parts, anchors, welds, joint pivots, part transforms, shape, color,
sizes and GLB geometry. They did not include a live Studio playtest.
