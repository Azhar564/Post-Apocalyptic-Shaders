using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;

namespace PostApocalypticShaders.Samples
{
    /// <summary>
    /// Draws settled rubble as one mesh instead of hundreds of pieces. The pieces keep their colliders but no longer move.
    /// </summary>
    public class MergedRubble
    {
        // Shared by all buildings: new lists for every building made enough garbage to cause a visible hiccup
        static readonly List<Vector3> points = new(16384), normals = new(16384);
        static readonly List<Vector3> wallPoints = new(16384), wallNormals = new(16384); // before the fall, for the weathering pattern
        static readonly List<Vector2> flags = new(16384);
        static readonly List<Color> colors = new(16384);
        static readonly List<int> triangles = new(32768);
        static readonly List<Vector3> piecePoints = new(256), pieceNormals = new(256), pieceWallPoints = new(256);
        static readonly List<Color> pieceColors = new(256);
        static readonly List<int> pieceTriangles = new(512);

        static readonly Vector2 MergedFlag = new(-1, 0); // tells the Ruin shader to use wallNormals

        readonly List<MeshRenderer> hidden = new();
        GameObject gameObject;
        Mesh mesh;

        /// <returns>null if there is nothing to merge</returns>
        public static MergedRubble Create(Transform building, FacadeCollapse.Piece[] pieces)
        {
            points.Clear();
            normals.Clear();
            wallPoints.Clear();
            wallNormals.Clear();
            flags.Clear();
            colors.Clear();
            triangles.Clear();

            var rubble = new MergedRubble();
            foreach (var piece in pieces)
            {
                bool lies = piece.body && piece.state == FacadeCollapse.State.Resting && !piece.visibleBefore;
                if (!lies || !piece.body.TryGetComponent<MeshFilter>(out var filter)) continue;
                Append(filter);
                rubble.Hide(filter.GetComponent<MeshRenderer>());
                piece.body.isKinematic = true;
            }
            if (rubble.hidden.Count == 0) return null;

            rubble.BuildObject(building);
            return rubble;
        }

        /// <summary>Deletes the merged mesh and shows the pieces again.</summary>
        public void Remove()
        {
            Object.Destroy(mesh);
            Object.Destroy(gameObject);
            foreach (var renderer in hidden)
                if (renderer) renderer.enabled = true;
        }

        static void Append(MeshFilter piece)
        {
            var source = piece.sharedMesh;
            source.GetVertices(piecePoints);
            source.GetNormals(pieceNormals);
            source.GetUVs(2, pieceWallPoints);
            source.GetColors(pieceColors);
            source.GetTriangles(pieceTriangles, 0);

            int first = points.Count;
            var position = piece.transform.localPosition;
            var rotation = piece.transform.localRotation;
            for (int i = 0; i < piecePoints.Count; i++)
            {
                points.Add(position + rotation * piecePoints[i]);
                normals.Add(rotation * pieceNormals[i]);
                wallPoints.Add(pieceWallPoints[i]);
                wallNormals.Add(pieceNormals[i]);
                flags.Add(MergedFlag);
                colors.Add(pieceColors[i]);
            }
            foreach (int index in pieceTriangles) triangles.Add(first + index);
        }

        void Hide(MeshRenderer piece)
        {
            piece.enabled = false;
            hidden.Add(piece);
        }

        void BuildObject(Transform building)
        {
            mesh = new Mesh { name = building.name + " (merged)", indexFormat = points.Count > 65000 ? IndexFormat.UInt32 : IndexFormat.UInt16 };
            mesh.SetVertices(points);
            mesh.SetNormals(normals);
            mesh.SetColors(colors);
            mesh.SetUVs(1, flags);
            mesh.SetUVs(2, wallPoints);
            mesh.SetUVs(3, wallNormals);
            mesh.SetTriangles(triangles, 0);
            mesh.UploadMeshData(true);

            var example = hidden[^1];
            gameObject = new GameObject("Merged rubble") { layer = example.gameObject.layer, hideFlags = HideFlags.DontSave };
            gameObject.transform.SetParent(building, false);
            gameObject.AddComponent<MeshFilter>().sharedMesh = mesh;
            var renderer = gameObject.AddComponent<MeshRenderer>();
            renderer.sharedMaterial = example.sharedMaterial;
            renderer.shadowCastingMode = example.shadowCastingMode;
            renderer.lightProbeUsage = example.lightProbeUsage;
            renderer.reflectionProbeUsage = example.reflectionProbeUsage;
        }
    }
}
