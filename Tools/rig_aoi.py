"""Build the Aoi MOC3 from the original full-canvas UVs. This only writes model data."""
from pathlib import Path
import json
import math
import numpy as np
import mapbox_earcut
from autorig.build import ArtMeshSpec, RigBuilder
from autorig.mesh import Mesh

out = Path(__file__).resolve().parents[1] / 'Live2D'
rig = RigBuilder(872, 1804)
turn = rig.add_param('ParamFocus', -0.1, 1, 0, [-0.1, 0, 0.5, 1])
breath = rig.add_param('ParamBreath', 0, 1, 0.5, [0, 1])
swing = rig.add_param('ParamHairFront', -1, 1, 0, [-1, 1])
look = rig.add_param('ParamEyeBallY', -1, 0, 0, [-1, 0])
left = rig.add_param('ParamEyeLOpen', 0, 1, 1, [0, 1])
right = rig.add_param('ParamEyeROpen', 0, 1, 1, [0, 1])
pen_x = rig.add_param('ParamPenX', -12, 12, 0, [-12, 0, 12])
pen_y = rig.add_param('ParamPenY', -12, 6, 0, [-12, 6])

stroke = rig.add_param('ParamStroke', 0, 1, 0, list(np.linspace(0, 1, 73)))
ink = rig.add_param('ParamInk', 0, 1, 0, [0, 1])
opacity = {}
def layer(name, texture, points, params=(), move=None, triangles=None, alpha=None):
    points = np.asarray(points, dtype=float)
    if triangles is None:
        triangles = mapbox_earcut.triangulate_float64(points, np.array([len(points)], dtype=np.uint32))
    def local(xy):
        return (xy - [436, 902]) * [1, -1]
    uv = points / [872, 1804]
    uv[:, 1] = 1 - uv[:, 1]
    mesh = Mesh(local(points), uv, np.asarray(triangles, dtype=np.uint16))
    def pose(cell):
        values = [rig.params[p].keys[i] for p, i in zip(params, cell)]
        if alpha:
            opacity.setdefault(name, []).append(alpha(values[-1]))
        return local(move(points.copy(), *values)) if move else mesh.verts
    rig.add_mesh(ArtMeshSpec(name, mesh, rig.add_part('Part' + name), texture_no=texture,
                             draw_order=100 + len(rig.meshes), bound_params=list(params), deform=pose))

def ease(x):
    x = np.clip(x, 0, 1)
    return x*x*(3-2*x)

def upper(xy, nod, air, hair, *_):
    # Project a rounded head about the neck. Shoulders follow the chest;
    # the desk and forearm anchors are stationary throughout the breath.
    x, y = xy.T
    weight = ease((725-y)/113)
    z = 70 + 100*np.exp(-((x-466)/150)**2-((y-492)/182)**2)
    yaw, pitch, roll = -0.134*nod, 0.218*nod, -0.076*nod
    dx, dy = x-540, y-625
    side = dx*math.cos(yaw)+z*math.sin(yaw)
    depth = z*math.cos(yaw)-dx*math.sin(yaw)
    down = dy*math.cos(pitch)+depth*math.sin(pitch)
    X = x + weight*(side*math.cos(roll)-down*math.sin(roll)-dx)
    Y = y + weight*(side*math.sin(roll)+down*math.cos(roll)-dy)
    chest = ease((896-y)/200)*ease((870-x)/150)*ease((x-260)/60)
    Y -= (air-0.5)*6*(weight+(1-weight)*chest)
    # Hair inertia falls off towards the tie. Never displace the facial features.
    tail = np.exp(-((x-636)/53)**2-((y-790)/75)**2)
    fringe = np.exp(-((x-318)/39)**2-((y-522)/83)**2)
    X += hair*(tail*4.8 + fringe*2.4)
    return np.column_stack([X,Y])

def wrist(xy, dx, dy):
    # Rotate around the pencil point, then translate to the contact location.
    a = -0.0058*dx
    c,s = math.cos(a),math.sin(a)
    return (xy-[170,972]) @ np.array([[c,s],[-s,c]]) + [170+dx,972+dy]

layer('Studio',0,[(0,0),(872,0),(872,1804),(0,1804)])
# Variable-width strips in source pixels. Subdivide between landmarks for the neck
# transition. The foreground, including the other hand, must stay on the paper.
rows = [(254,408,476),(261,376,493),(278,346,549),(310,313,594),
        (358,285,622),(409,262,657),(464,254,692),(512,257,705),
        (553,266,706),(580,290,736),(605,328,749),(614,334,755),
        (636,355,793),(684,328,821),(736,286,846),(771,281,867),
        (783,252,872),(814,244,872),(843,231,872),(866,222,872),
        (895,225,872),(918,238,872),(926,256,872),(937,210,872),(947,205,872),(977,204,872),
        (986,0,872),(1804,0,872)]
pts, idx = [], []
cols = 28
for i,(y,x0,x1) in enumerate(rows):
    pts.extend((x,y) for x in np.linspace(x0,x1,cols))
    if i:
        for j in range((i-1)*cols,i*cols-1):
            idx.extend([j,j+cols,j+1,j+1,j+cols,j+cols+1])
layer('Portrait',1,pts,[turn,breath,swing],upper,idx)
# Screen left is the character's right. Both eyelids follow the same skull.
for suffix, control, poly in [
    ('R',right,[(367,517),(384,502),(409,496),(435,504),(444,526),(415,544),(384,555)]),
    ('L',left,[(469,476),(496,455),(527,448),(548,458),(551,482),(519,505),(483,513)])]:
    layer('Gaze'+suffix,2,poly,[turn,breath,swing,look],upper,alpha=lambda v:-v)
    layer('Lid'+suffix,3,poly,[turn,breath,swing,control],upper,alpha=lambda v:1-v)

# Carry the cast shadow under the cuff across the clean sketchbook.
# The atlas samples bare paper just beside the hand, clear of the pencil.
shadow = [(155,917),(259,917),(261,929),(211,945),(210,976),(176,976),(168,973),(158,950)]
layer('Paper',1,shadow)
rig.meshes[-1].mesh.uvs = np.array([(x/872, 1-y/1804) for x,y in
    [(208,935),(259,927),(261,929),(211,945),(210,976),(176,976),(166,974),(158,950)]])
# A growing graphite line, drawn behind the moving nib.
def pencil_line(xy, progress, opacity):
    u = np.minimum(progress, np.arange(len(xy))//2 / 72)
    a = 2*np.pi*u
    xy[:,0] = 164 + 13*u + 4.4*np.sin(9*a)
    xy[:,1] = 972 - 3*np.sin(a/2) + 2.6*np.sin(9*a) + 1.2*np.sin(3*a)
    xy[::2,1] += 0.52
    xy[1::2,1] -= 0.52
    return xy
strip = [v for i in range(0,144,2) for v in (i,i+1,i+2,i+1,i+3,i+2)]
layer('PencilLine',1,[(225,815)]*146,[stroke,ink],pencil_line,strip,lambda value:value*0.55)
layer('WritingHand',1,[(204,848),(231,776),(235,772),(242,772),(244,778),(216,853),
      (260,854),(287,868),(293,890),(291,926),(242,925),(226,928),(203,929),(196,930),(202,943),
      (197,948),(185,947),(169,974),(171,947),(147,943),(128,935),(123,925),
      (117,914),(118,896),(128,880),(131,866),(145,855),(151,844),(156,839),(164,837),
      (174,838)], [pen_x,pen_y], wrist)
moc = rig.build()
for i,spec in enumerate(rig.meshes):
    if spec.name in opacity:
        start = moc['art_mesh_src.keyform_off'][i]
        values = opacity[spec.name]
        moc['art_mesh_key_src.opacity'][start:start+len(values)] = values
moc['art_mesh_src.drawable_flag'] = [4]*len(rig.meshes)
(out/'Aoi.moc3').write_bytes(moc.to_bytes())
for name in ('Aoi','Teal'):
    manifest = dict(Version=3, FileReferences=dict(Moc='Aoi.moc3',
                    Textures=['EmptyStudio.png',name+'Idle.png','AoiGaze.png','AoiBlink.png']),
                    Groups=[dict(Target='Parameter',Name='EyeBlink',Ids=['ParamEyeLOpen','ParamEyeROpen'])])
    (out/(name+'.model3.json')).write_text(json.dumps(manifest,indent=2)+'\n')
