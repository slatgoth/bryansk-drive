"""Numerical 3-point turn feasibility check, using Granta wheelbase and steering geometry.

This proves a low-speed kinematic path exists; it is not an actual dynamic drive test.
Wheel footprints conservatively include full tyre radius longitudinally (rather than
just contact patch), and both front wheels' individual Ackermann steer angles.
"""
import argparse,json,math,sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--width",type=float,default=6.5)
    parser.add_argument("--center-z",type=float,default=-44.0)
    parser.add_argument("--start-x",type=float,default=-10.0)
    parser.add_argument("--start-z",type=float,default=-42.5)
    parser.add_argument("--steer",type=float,default=0.50,help="Bicycle steer angle rad, below measured 0.56 limit")
    parser.add_argument("--svg",type=Path,help="Optional standalone path diagram output")
    args=parser.parse_args()
    car=json.loads((ROOT/"data/granta.json").read_text(encoding="utf-8-sig"))
    L=float(car["wheelbase"]); radius=float(car["wheel_radius"])
    front_track=float(car["front_track"]);rear_track=float(car["rear_track"])
    tyre_width=.175 # 175/65 R14
    R=L/math.tan(args.steer)
    # x is east; lateral y is positive toward driver's left (north, world -Z).
    # Position is rear axle midpoint, not vehicle center.
    start=(args.start_x-L/2,args.center_z-args.start_z,0.0)

    def simulate(angles,resolution=math.radians(1.0),record=False):
        x,y,h=start; points=[(x,y,h,0)]; lo=math.inf; hi=-math.inf
        def footprint(x,y,h,curv):
            yl=[]; offsets=[]
            for ahead,track in [(0.0,rear_track),(L,front_track)]:
                for side in (-1,1):
                    offset=track*side/2
                    # Exact Ackermann front wheel angle. Local positive y = left.
                    steer=0.0 if ahead==0.0 else math.atan(L/(abs(1/curv)-math.copysign(offset,curv)))*math.copysign(1,curv)
                    wx=x+ahead*math.cos(h)-offset*math.sin(h)
                    wy=y+ahead*math.sin(h)+offset*math.cos(h)
                    hy=h+steer
                    for a in [-radius,radius]:
                        for b in [-tyre_width/2,tyre_width/2]:
                            px=wx+a*math.cos(hy)-b*math.sin(hy)
                            py=wy+a*math.sin(hy)+b*math.cos(hy)
                            yl.append(py)
                            if record: offsets.append((px,py))
            return min(yl),max(yl),offsets
        outlines=[]
        for i,(degrees,signed_R) in enumerate(zip(angles,[R,-R,R])):
            h0=h; x0=x;y0=y
            n=max(1,math.ceil(math.radians(degrees)/resolution))
            for j in range(n+1):
                t=h0+math.radians(degrees)*j/n
                xx=x0+signed_R*(math.sin(t)-math.sin(h0))
                yy=y0-signed_R*(math.cos(t)-math.cos(h0))
                mn,mx,outline=footprint(xx,yy,t,1/signed_R)
                lo=min(lo,mn);hi=max(hi,mx)
                if record:points.append((xx,yy,t,i+1));outlines.append(outline)
            x,y,h=xx,yy,t
        # Continue 2m east-to-west using the final heading.
        for j in range(1,21):
            xx=x+math.cos(h)*j/10;yy=y+math.sin(h)*j/10
            # 1e-9 curvature approximates straight, avoids division by zero.
            mn,mx,outline=footprint(xx,yy,h,1e-9)
            lo=min(lo,mn);hi=max(hi,mx)
            if record:points.append((xx,yy,h,4));outlines.append(outline)
        margin=min(args.width/2-hi,lo+args.width/2)
        return margin,(x,y,h),lo,hi,points,outlines

    best=None
    for a in range(35,91,2):
        for b in range(20,83,2):
            c=180-a-b
            if c<25 or c>110:continue
            margins,end,lo,hi,_,_=simulate((a,b,c),math.radians(2))
            if not 0.85<end[1]<args.width/2-0.8:continue
            # Favor clearance and final lane center.
            cost=margins-0.03*abs(end[1]-args.width/4)
            if best is None or cost>best[0]:best=(cost,(a,b,c))
    if best is None:
        print("FAIL no candidate with correct outgoing lane");return 1
    angles=best[1]
    margins,end,lo,hi,points,outlines=simulate(angles,math.radians(0.15),True)
    print(f"Road width={args.width:.2f}m, steer={args.steer:.3f}rad, rear axle radius={R:.3f}m.")
    print(f"Forward-left {angles[0]}deg ({R*math.radians(angles[0]):.2f}m) -> reverse-right {angles[1]}deg ({R*math.radians(angles[1]):.2f}m) -> forward-left {angles[2]}deg ({R*math.radians(angles[2]):.2f}m); 1 reverse engagement.")
    print(f"Final outgoing lane center-left offset={end[1]:.3f}m. Heading={math.degrees(end[2]):.1f}deg. Tire footprint span={hi-lo:.3f}m; minimum clearance={margins:.3f}m.")
    print("Forward exit 2m verified, no road-edge crossings." if margins>0.0 else "FAIL tire crosses road edge.")
    if args.svg:
        # Simple standalone schematic, original numerical coordinates.
        all_x=[p[0] for p in points]
        xmin,xmax=min(all_x)-2,max(all_x)+3
        W=1000;H=460;spanx=xmax-xmin
        scale=min((W-70)/spanx,(H-90)/(args.width+1))
        X=lambda x:40+(x-xmin)*scale
        Y=lambda y:H/2-y*scale
        colors=["#9cb6cf","#a4ffd0","#ffce8b","#a4ffd0","#82b9ff"]
        svg=[f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}">','<rect width="100%" height="100%" fill="#111a24"/>', '<text x="30" y="28" font-size="18" font-family="sans-serif" fill="#eee">DriveLab • Three-point turn • Numerical wheel-footprint feasibility</text>']
        for y in [-args.width/2,args.width/2]:
            svg.append(f'<path d="M {X(xmin):.1f} {Y(y):.1f} H {X(xmax):.1f}" stroke="#f6e1bb" stroke-width="2" fill="none"/>')
        for s in range(1,5):
            q=[(x,y) for x,y,h,d in points if d==s]
            poly=" ".join(f"{X(x):.1f},{Y(y):.1f}" for x,y in q)
            svg.append(f'<polyline points="{poly}" fill="none" stroke="{colors[s]}" stroke-width="3"/>')
        for outline in outlines[::max(1,len(outlines)//32)]:
            for i in range(4):
                poly=" ".join(f"{X(x):.1f},{Y(y):.1f}" for x,y in (outline[i*4],outline[i*4+1],outline[i*4+3],outline[i*4+2]))
                svg.append(f'<polygon points="{poly}" stroke="#b3c9dc" stroke-opacity=".35" fill="#63778a" fill-opacity=".08"/>')
        svg.append(f'<text x="30" y="{H-12}" font-family="sans-serif" font-size="16" fill="#cde3f7">Width {args.width:.2f} m · clearance {margins:.3f} m · conservative full-wheel footprints · one reverse engagement</text></svg>')
        args.svg.parent.mkdir(parents=True,exist_ok=True)
        args.svg.write_text("\n".join(svg),encoding="utf-8")
    return 0 if margins>0.10 else 1

if __name__=="__main__":sys.exit(main())

